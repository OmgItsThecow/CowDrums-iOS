import CoreMIDI
import Foundation

/// Native iOS CoreMIDI input manager supporting USB-C / Lightning MIDI and Bluetooth LE MIDI controllers.
final class CoreMidiManager {
    private var clientRef = MIDIClientRef()
    private var inputPortRef = MIDIPortRef()
    private var isStarted = false

    var onNoteOn: ((Int, Float, Int) -> Void)?  // note, velocity (0..1), channel (0..15)
    var onNoteOff: ((Int, Int) -> Void)?        // note, channel (0..15)

    func start() {
        guard !isStarted else { return }
        let clientStatus = MIDIClientCreateWithBlock("CowDrums-MIDI" as CFString, &clientRef) { [weak self] _ in
            self?.connectAllSources()
        }
        guard clientStatus == noErr else { return }

        let portStatus = MIDIInputPortCreateWithProtocol(
            clientRef,
            "CowDrums-In" as CFString,
            ._1_0,
            &inputPortRef
        ) { [weak self] eventList, _ in
            self?.handleEventList(eventList)
        }
        guard portStatus == noErr else { return }

        isStarted = true
        connectAllSources()
    }

    func stop() {
        guard isStarted else { return }
        MIDIPortDispose(inputPortRef)
        MIDIClientDispose(clientRef)
        isStarted = false
    }

    private func connectAllSources() {
        let count = MIDIGetNumberOfSources()
        for i in 0..<count {
            let src = MIDIGetSource(i)
            MIDIPortConnectSource(inputPortRef, src, nil)
        }
    }

    private func handleEventList(_ eventListPtr: UnsafePointer<MIDIEventList>) {
        var packet = eventListPtr.pointee.packet
        for _ in 0..<eventListPtr.pointee.numPackets {
            let word = packet.words.0
            let messageType = (word >> 28) & 0xF
            if messageType == 0x2 { // MIDI 1.0 Channel Voice
                let status = Int((word >> 16) & 0xFF)
                let cmd = status & 0xF0
                let ch = status & 0x0F
                let data1 = Int((word >> 8) & 0x7F)
                let data2 = Int(word & 0x7F)
                if cmd == 0x90 && data2 > 0 {
                    onNoteOn?(data1, Float(data2) / 127.0, ch)
                } else if cmd == 0x80 || (cmd == 0x90 && data2 == 0) {
                    onNoteOff?(data1, ch)
                }
            }
            packet = MIDIEventPacketNext(&packet).pointee
        }
    }
}
