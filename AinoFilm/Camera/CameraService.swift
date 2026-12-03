//
//  CameraService.swift
//  AinoFilm
//
//  Created by Andrea D'Arpa on 12/3/26.
//


import Foundation
import Combine
import AVFoundation
import Photos
import CoreGraphics
import CoreMedia
import CoreVideo

nonisolated final class CameraService: NSObject,
    ObservableObject,
    AVCapturePhotoCaptureDelegate,
    AVCaptureVideoDataOutputSampleBufferDelegate,
    @unchecked Sendable {

    // MARK: - Published State

    @MainActor @Published private(set) var isRunning = false
    @MainActor @Published private(set) var isCapturing = false
    @MainActor @Published private(set) var capabilities: CameraCapabilities?
    @MainActor @Published private(set) var errorMessage: String?
    @MainActor @Published private(set) var previewImage: CGImage?

    // MARK: - Capture Session

    let session = AVCaptureSession()

    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()

    private var device: AVCaptureDevice?
    private var isConfigured = false

    private var rotationCoordinator:
        AVCaptureDevice.RotationCoordinator?

    private var rotationObservation: NSKeyValueObservation?
    // MARK: - Queues

    private let sessionQueue = DispatchQueue(
        label: "film.camera.session"
    )

    private let previewQueue = DispatchQueue(
        label: "film.camera.preview",
        qos: .userInteractive
    )

    private let processingQueue = DispatchQueue(
        label: "film.camera.processing",
        qos: .userInitiated
    )

    // MARK: - Film Engine

    private let filmEngine = FilmEngine()

    private let recipeLock = NSLock()

    private var activeRecipe = FilmRecipe.neutral

    private var captureRecipe = FilmRecipe.neutral

    private var lastPreviewTime: Double = -1

    // MARK: - Authorization

    func start() {

        switch AVCaptureDevice.authorizationStatus(for: .video) {

        case .authorized:

            configureAndStart()

        case .notDetermined:

            AVCaptureDevice.requestAccess(for: .video) {
                [weak self] granted in

                if granted {
                    self?.configureAndStart()
                } else {
                    self?.reportError("Camera access denied.")
                }
            }

        default:

            reportError("Camera access denied.")
        }
    }
    
    // MARK: - Camera Rotation

    private func configureRotation(
        for device: AVCaptureDevice
    ) {
        let coordinator = AVCaptureDevice.RotationCoordinator(
            device: device,
            previewLayer: nil
        )

        rotationCoordinator = coordinator

        rotationObservation = coordinator.observe(
            \.videoRotationAngleForHorizonLevelCapture,
            options: [.initial, .new]
        ) { [weak self] coordinator, _ in

            let angle =
                coordinator.videoRotationAngleForHorizonLevelCapture

            self?.updateRotation(angle)
        }
    }

    private func updateRotation(_ angle: CGFloat) {

        sessionQueue.async { [weak self] in

            guard let self else { return }

            let normalizedAngle =
                (angle / 90).rounded() * 90

            let rotation =
                (normalizedAngle + 360)
                    .truncatingRemainder(dividingBy: 360)

            if let connection = self.videoOutput.connection(
                with: .video
            ),
               connection.isVideoRotationAngleSupported(rotation) {

                connection.videoRotationAngle = rotation
            }

            if let connection = self.photoOutput.connection(
                with: .video
            ),
               connection.isVideoRotationAngleSupported(rotation) {

                connection.videoRotationAngle = rotation
            }

            print("[Camera] Rotation: \(rotation)°")
        }
    }

    // MARK: - Session Lifecycle

    private func configureAndStart() {

        sessionQueue.async { [weak self] in

            guard let self else { return }

            if !self.isConfigured {

                guard self.configureSession() else {
                    return
                }
            }

            if !self.session.isRunning {

                self.session.startRunning()
            }

            let running = self.session.isRunning

            print("[Camera] Session running: \(running)")

            DispatchQueue.main.async {

                self.isRunning = running

                if running {
                    self.errorMessage = nil
                }
            }
        }
    }

    func stop() {

        sessionQueue.async { [weak self] in

            guard let self else { return }

            if self.session.isRunning {

                self.session.stopRunning()
            }

            DispatchQueue.main.async {

                self.isRunning = false
                self.previewImage = nil
            }

            print("[Camera] Session stopped")
        }
    }

    // MARK: - Session Configuration

    private func configureSession() -> Bool {

        session.beginConfiguration()

        session.sessionPreset = .photo

        guard let camera = AVCaptureDevice.default(
            .builtInWideAngleCamera,
            for: .video,
            position: .back
        ) else {

            session.commitConfiguration()

            reportError("Camera unavailable.")

            return false
        }

        do {

            let input = try AVCaptureDeviceInput(
                device: camera
            )

            // Camera input

            guard session.canAddInput(input) else {

                session.commitConfiguration()

                reportError("Cannot add camera input.")

                return false
            }

            session.addInput(input)

            print("[Camera] Input added")

            // Photo output

            guard session.canAddOutput(photoOutput) else {

                session.removeInput(input)
                session.commitConfiguration()

                reportError("Cannot add photo output.")

                return false
            }

            session.addOutput(photoOutput)

            photoOutput.maxPhotoQualityPrioritization = .quality

            print("[Camera] Photo output added")

            // Live video output

            guard session.canAddOutput(videoOutput) else {

                session.removeOutput(photoOutput)
                session.removeInput(input)
                session.commitConfiguration()

                reportError("Cannot add video output.")

                return false
            }

            videoOutput.alwaysDiscardsLateVideoFrames = true

            videoOutput.videoSettings = [
                kCVPixelBufferPixelFormatTypeKey as String:
                    Int(kCVPixelFormatType_32BGRA)
            ]

            session.addOutput(videoOutput)

            videoOutput.setSampleBufferDelegate(
                self,
                queue: previewQueue
            )

            print("[Camera] Video output added")

            device = camera

            // Orientation is handled by FilmEngine.

            session.commitConfiguration()
            configureRotation(for: camera)
            isConfigured = true

            print("[Camera] Configuration completed")

            let capabilities = CameraCapabilities(
                device: camera,
                output: photoOutput
            )

            capabilities.printReport()

            DispatchQueue.main.async {

                self.capabilities = capabilities
            }

            return true

        } catch {

            session.commitConfiguration()

            reportError(error.localizedDescription)

            return false
        }
    }

    // MARK: - Film Recipe

    func setRecipe(_ recipe: FilmRecipe) {

        recipeLock.lock()

        activeRecipe = recipe

        recipeLock.unlock()

        print("[Film] Selected recipe: \(recipe.name)")
    }

    private func currentRecipe() -> FilmRecipe {

        recipeLock.lock()

        defer {
            recipeLock.unlock()
        }

        return activeRecipe
    }

    // MARK: - Manual Exposure

    func setExposure(
        iso: Float,
        duration: Double
    ) {

        sessionQueue.async { [weak self] in

            guard let self,
                  let device = self.device,
                  device.isExposureModeSupported(.custom),
                  iso.isFinite,
                  duration.isFinite,
                  duration > 0 else {
                return
            }

            let format = device.activeFormat

            let safeISO = min(
                max(iso, format.minISO),
                format.maxISO
            )

            let requestedDuration = CMTime(
                seconds: duration,
                preferredTimescale: 1_000_000_000
            )

            let safeDuration = CMTimeMinimum(
                CMTimeMaximum(
                    requestedDuration,
                    format.minExposureDuration
                ),
                format.maxExposureDuration
            )

            do {

                try device.lockForConfiguration()

                defer {
                    device.unlockForConfiguration()
                }

                device.setExposureModeCustom(
                    duration: safeDuration,
                    iso: safeISO,
                    completionHandler: nil
                )

            } catch {

                self.reportError(error.localizedDescription)
            }
        }
    }

    func setAutoExposure() {

        sessionQueue.async { [weak self] in

            guard let self,
                  let device = self.device,
                  device.isExposureModeSupported(
                    .continuousAutoExposure
                  ) else {
                return
            }

            do {

                try device.lockForConfiguration()

                defer {
                    device.unlockForConfiguration()
                }

                device.exposureMode = .continuousAutoExposure

            } catch {

                self.reportError(error.localizedDescription)
            }
        }
    }

    // MARK: - Manual Focus

    func setFocus(position: Float) {

        sessionQueue.async { [weak self] in

            guard let self,
                  let device = self.device,
                  device.isLockingFocusWithCustomLensPositionSupported,
                  position.isFinite else {
                return
            }

            let safePosition = min(
                max(position, 0),
                1
            )

            do {

                try device.lockForConfiguration()

                defer {
                    device.unlockForConfiguration()
                }

                device.setFocusModeLocked(
                    lensPosition: safePosition,
                    completionHandler: nil
                )

            } catch {

                self.reportError(error.localizedDescription)
            }
        }
    }

    func setAutoFocus() {

        sessionQueue.async { [weak self] in

            guard let self,
                  let device = self.device,
                  device.isFocusModeSupported(
                    .continuousAutoFocus
                  ) else {
                return
            }

            do {

                try device.lockForConfiguration()

                defer {
                    device.unlockForConfiguration()
                }

                device.focusMode = .continuousAutoFocus

            } catch {

                self.reportError(error.localizedDescription)
            }
        }
    }

    // MARK: - Manual White Balance

    func setWhiteBalance(
        temperature: Float,
        tint: Float = 0
    ) {

        sessionQueue.async { [weak self] in

            guard let self,
                  let device = self.device,
                  device.isLockingWhiteBalanceWithCustomDeviceGainsSupported,
                  temperature.isFinite,
                  tint.isFinite else {
                return
            }

            let values = AVCaptureDevice
                .WhiteBalanceTemperatureAndTintValues(
                    temperature: temperature,
                    tint: tint
                )

            do {

                try device.lockForConfiguration()

                defer {
                    device.unlockForConfiguration()
                }

                var gains = device.deviceWhiteBalanceGains(
                    for: values
                )

                let maxGain = device.maxWhiteBalanceGain

                gains.redGain = min(
                    max(gains.redGain, 1),
                    maxGain
                )

                gains.greenGain = min(
                    max(gains.greenGain, 1),
                    maxGain
                )

                gains.blueGain = min(
                    max(gains.blueGain, 1),
                    maxGain
                )

                device.setWhiteBalanceModeLocked(
                    with: gains,
                    completionHandler: nil
                )

            } catch {

                self.reportError(error.localizedDescription)
            }
        }
    }

    func setAutoWhiteBalance() {

        sessionQueue.async { [weak self] in

            guard let self,
                  let device = self.device,
                  device.isWhiteBalanceModeSupported(
                    .continuousAutoWhiteBalance
                  ) else {
                return
            }

            do {

                try device.lockForConfiguration()

                defer {
                    device.unlockForConfiguration()
                }

                device.whiteBalanceMode =
                    .continuousAutoWhiteBalance

            } catch {

                self.reportError(error.localizedDescription)
            }
        }
    }

    // MARK: - Live Preview Delegate

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {

        guard output === videoOutput else {
            return
        }

        guard let pixelBuffer =
            CMSampleBufferGetImageBuffer(sampleBuffer)
        else {

            print("[Preview] Missing pixel buffer")

            return
        }

        // Limit preview to 30 FPS.

        let timestamp =
            CMSampleBufferGetPresentationTimeStamp(
                sampleBuffer
            ).seconds

        if lastPreviewTime >= 0,
           timestamp >= lastPreviewTime,
           timestamp - lastPreviewTime < 1.0 / 30.0 {

            return
        }

        let isFirstFrame = lastPreviewTime < 0

        lastPreviewTime = timestamp

        if isFirstFrame {

            print("[Preview] First frame received")

            print(
                "[Preview] Resolution: " +
                "\(CVPixelBufferGetWidth(pixelBuffer))x" +
                "\(CVPixelBufferGetHeight(pixelBuffer))"
            )
        }

        // Get a thread-safe copy of the active recipe.

        let recipe = currentRecipe()

        // Apply film simulation to the video frame.

        guard let cgImage = filmEngine.makePreviewImage(
            from: pixelBuffer,
            recipe: recipe
        ) else {

            print("[Preview] Rendering failed")

            return
        }

        if isFirstFrame {

            print("[Preview] First frame rendered")
        }

        // Publish the rendered frame on the main thread.

        DispatchQueue.main.async {

            guard self.isRunning else { return }

            self.previewImage = cgImage
        }
    }

    // MARK: - Photo Capture

    @MainActor
    func capturePhoto() {

        guard isRunning, !isCapturing else {
            return
        }

        isCapturing = true
        errorMessage = nil

        let recipe = currentRecipe()

        sessionQueue.async { [weak self] in

            guard let self else {
                return
            }

            guard self.session.isRunning else {

                self.reportError("Camera session is not running.")

                return
            }

            // Preserve the selected recipe at shutter time.

            self.captureRecipe = recipe

            let settings: AVCapturePhotoSettings

            // RAW is used only as an intermediate format.

            if let rawFormat = self.photoOutput
                .availableRawPhotoPixelFormatTypes.first {

                settings = AVCapturePhotoSettings(
                    rawPixelFormatType: rawFormat
                )

                print("[Capture] RAW acquisition")

            } else {

                settings = AVCapturePhotoSettings(
                    format: [
                        AVVideoCodecKey: AVVideoCodecType.jpeg
                    ]
                )

                settings.photoQualityPrioritization = .quality

                print("[Capture] JPEG acquisition")
            }

            print("[Capture] Recipe: \(recipe.name)")

            self.photoOutput.capturePhoto(
                with: settings,
                delegate: self
            )
        }
    }

    // MARK: - Photo Capture Delegate

    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {

        if let error {

            reportError(error.localizedDescription)

            return
        }

        guard let data = photo.fileDataRepresentation() else {

            reportError("Unable to process photo.")

            return
        }

        let isRAW = photo.isRawPhoto

        print("[Capture] RAW input: \(isRAW)")
        print("[Capture] Input size: \(data.count) bytes")

        sessionQueue.async { [weak self] in

            guard let self else {
                return
            }

            let recipe = self.captureRecipe

            self.processingQueue.async {

                let result: Data?

                if isRAW {

                    result = self.filmEngine.processRAW(
                        data,
                        recipe: recipe
                    )

                } else {

                    result = self.filmEngine.processJPEG(
                        data,
                        recipe: recipe
                    )
                }

                guard let result else {

                    self.reportError(
                        "Film simulation processing failed."
                    )

                    return
                }

                print("[Film] Applied recipe: \(recipe.name)")

                print(
                    "[Film] JPEG output: \(result.count) bytes"
                )

                self.savePhoto(result)
            }
        }
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishCaptureFor resolvedSettings:
            AVCaptureResolvedPhotoSettings,
        error: Error?
    ) {

        if let error {

            reportError(error.localizedDescription)
        }
    }

    // MARK: - Photo Library

    private func savePhoto(_ data: Data) {

        PHPhotoLibrary.requestAuthorization(
            for: .addOnly
        ) { [weak self] status in

            guard status == .authorized ||
                  status == .limited else {

                self?.reportError(
                    "Photo library access denied."
                )

                return
            }

            PHPhotoLibrary.shared().performChanges({

                let request = PHAssetCreationRequest.forAsset()

                request.addResource(
                    with: .photo,
                    data: data,
                    options: nil
                )

            }) { [weak self] success, error in

                if let error {

                    self?.reportError(
                        error.localizedDescription
                    )

                    return
                }

                if success {

                    print("[Storage] Photo saved successfully")

                } else {

                    self?.reportError(
                        "Unable to save photo."
                    )

                    return
                }

                DispatchQueue.main.async {

                    self?.isCapturing = false
                }
            }
        }
    }

    // MARK: - Error Handling

    private func reportError(_ message: String) {

        print("[Error] \(message)")

        DispatchQueue.main.async {

            self.errorMessage = message
            self.isCapturing = false
        }
    }
}
