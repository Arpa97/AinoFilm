//
//  CameraCapabilities.swift
//  AinoFilm
//
//  Created by Andrea D'Arpa on 12/3/26.
//
import AVFoundation

nonisolated struct CameraCapabilities: Sendable {
    let minISO: Float
    let maxISO: Float

    let minExposureDuration: Double
    let maxExposureDuration: Double

    let aperture: Float

    let supportsManualExposure: Bool
    let supportsManualFocus: Bool
    let supportsManualWhiteBalance: Bool

    let supportsRAW: Bool
    let rawFormats: [OSType]

    init(
        device: AVCaptureDevice,
        output: AVCapturePhotoOutput
    ) {
        let format = device.activeFormat

        minISO = format.minISO
        maxISO = format.maxISO

        minExposureDuration = format.minExposureDuration.seconds
        maxExposureDuration = format.maxExposureDuration.seconds

        aperture = device.lensAperture

        supportsManualExposure =
            device.isExposureModeSupported(.custom)

        supportsManualFocus =
            device.isLockingFocusWithCustomLensPositionSupported

        supportsManualWhiteBalance =
            device.isLockingWhiteBalanceWithCustomDeviceGainsSupported

        rawFormats = output.availableRawPhotoPixelFormatTypes
        supportsRAW = !rawFormats.isEmpty
    }

    func printReport() {
        print("""
        ===== CAMERA CAPABILITIES =====
        ISO MIN: \(minISO)
        ISO MAX: \(maxISO)
        EXPOSURE MIN: \(minExposureDuration) s
        EXPOSURE MAX: \(maxExposureDuration) s
        APERTURE: f/\(aperture)
        MANUAL EXPOSURE: \(supportsManualExposure)
        MANUAL FOCUS: \(supportsManualFocus)
        MANUAL WB: \(supportsManualWhiteBalance)
        RAW: \(supportsRAW)
        RAW FORMATS: \(rawFormats)
        ===============================
        """)
    }
}
