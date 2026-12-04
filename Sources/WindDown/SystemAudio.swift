import AudioToolbox
import WindDownCore
import CoreAudio
import Foundation

/// The Mac's sound output, through Core Audio: which device is in use, its volume and its mute.
enum SystemAudio {
    struct Device: Equatable {
        let id: AudioDeviceID
        /// Stays the same across launches and reconnections, unlike `id`.
        let uid: String
        let name: String
    }

    /// The device sound goes to now: the speakers, headphones, an AirPlay or Bluetooth output.
    static func defaultOutput() -> Device? {
        var id = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = Self.address(kAudioHardwarePropertyDefaultOutputDevice)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &id) == noErr,
              id != AudioDeviceID(kAudioObjectUnknown)
        else { return nil }
        return device(id)
    }

    /// Every device with outputs, to put back one that isn't the default any more.
    static func outputDevices() -> [Device] {
        var address = Self.address(kAudioHardwarePropertyDevices)
        var size = UInt32(0)
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.compactMap(device)
    }

    private static func device(_ id: AudioDeviceID) -> Device? {
        guard let uid = string(kAudioDevicePropertyDeviceUID, of: id) else { return nil }
        return Device(id: id, uid: uid, name: string(kAudioObjectPropertyName, of: id) ?? "Sound output")
    }

    /// The device's volume and mute. nil when it has neither control.
    static func level(of device: AudioDeviceID) -> SoundHold.Level? {
        let volume = self.volume(of: device)
        let muted = self.muted(of: device)
        guard volume != nil || muted != nil else { return nil }
        return SoundHold.Level(volume: volume, muted: muted ?? false)
    }

    /// Sets what the device has controls for: the volume when there is one, the mute when there is one.
    @discardableResult
    static func set(_ level: SoundHold.Level, on device: AudioDeviceID) -> Bool {
        var done = true
        // Unmute after the volume is up, and set the volume after muting, so nothing plays loud
        // for a moment in between.
        if level.muted {
            done = setMuted(true, on: device) && done
            if let volume = level.volume { _ = setVolume(volume, on: device) }
        } else {
            if let volume = level.volume { done = setVolume(volume, on: device) && done }
            done = setMuted(false, on: device) && done
        }
        return done
    }

    // MARK: Volume

    private static var mainVolume: AudioObjectPropertyAddress {
        address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, scope: kAudioDevicePropertyScopeOutput)
    }

    private static var scalarVolume: AudioObjectPropertyAddress {
        address(kAudioDevicePropertyVolumeScalar, scope: kAudioDevicePropertyScopeOutput)
    }

    static func volume(of device: AudioDeviceID) -> Double? {
        for candidate in [mainVolume, scalarVolume] {
            var address = candidate
            guard AudioObjectHasProperty(device, &address) else { continue }
            var value = Float32(0)
            var size = UInt32(MemoryLayout<Float32>.size)
            if AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr { return Double(value) }
        }
        return nil
    }

    @discardableResult
    static func setVolume(_ volume: Double, on device: AudioDeviceID) -> Bool {
        for candidate in [mainVolume, scalarVolume] {
            var address = candidate
            guard isSettable(device, &address) else { continue }
            var value = Float32(min(max(volume, 0), 1))
            if AudioObjectSetPropertyData(device, &address, 0, nil, UInt32(MemoryLayout<Float32>.size), &value) == noErr {
                return true
            }
        }
        return false
    }

    // MARK: Mute

    private static var mute: AudioObjectPropertyAddress {
        address(kAudioDevicePropertyMute, scope: kAudioDevicePropertyScopeOutput)
    }

    static func muted(of device: AudioDeviceID) -> Bool? {
        var address = mute
        guard AudioObjectHasProperty(device, &address) else { return nil }
        var value = UInt32(0)
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value != 0
    }

    @discardableResult
    static func setMuted(_ muted: Bool, on device: AudioDeviceID) -> Bool {
        var address = mute
        guard isSettable(device, &address) else { return false }
        var value = UInt32(muted ? 1 : 0)
        return AudioObjectSetPropertyData(device, &address, 0, nil, UInt32(MemoryLayout<UInt32>.size), &value) == noErr
    }

    // MARK: Helpers

    private static func isSettable(_ device: AudioDeviceID, _ address: inout AudioObjectPropertyAddress) -> Bool {
        guard AudioObjectHasProperty(device, &address) else { return false }
        var settable = DarwinBoolean(false)
        return AudioObjectIsPropertySettable(device, &address, &settable) == noErr && settable.boolValue
    }

    private static func string(_ selector: AudioObjectPropertySelector, of id: AudioObjectID) -> String? {
        var address = Self.address(selector)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value) == noErr, let value else { return nil }
        return value.takeRetainedValue() as String
    }

    private static func address(_ selector: AudioObjectPropertySelector,
                                scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }
}
