import AVFoundation
import Foundation

/// Genera buffer PCM in memoria per i click del metronomo (accento e suddivisione) senza file esterni.
public enum MetronomeBufferGenerator {
    public static func makeClickBuffer(
        frequency: Double,
        durationSeconds: Double = 0.045,
        amplitude: Float = 0.65,
        sampleRate: Double = 44100.0
    ) -> AVAudioPCMBuffer? {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) else {
            return nil
        }
        let frameCount = AVAudioFrameCount(max(1, Int(sampleRate * durationSeconds)))
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else {
            return nil
        }
        buffer.frameLength = frameCount

        guard let leftChannel = buffer.floatChannelData?[0],
              let rightChannel = buffer.floatChannelData?[1] else {
            return nil
        }

        let twoPiF = 2.0 * Double.pi * frequency
        for i in 0..<Int(frameCount) {
            let t = Double(i) / sampleRate
            let envelope = Float(exp(-t * 85.0))
            let sample = sin(Float(twoPiF * t)) * amplitude * envelope
            leftChannel[i] = sample
            rightChannel[i] = sample
        }
        return buffer
    }
}
