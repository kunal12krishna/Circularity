import AVFoundation
internal import CLame
import Foundation

/// Writes MP3 with LAME (ThirdParty/lame): macOS reads MP3 but has no encoder
/// for it. Takes interleaved 32-bit float, the same as `writeAudio` hands to
/// Core Audio for the other formats.
final class MP3Writer {
    /// The sample rates every MP3 player knows. Lower ones (8 to 12 kHz) are an
    /// unofficial extension that some players refuse.
    static let sampleRates: [Double] = [16_000, 22_050, 24_000, 32_000, 44_100, 48_000]

    /// The rate to encode at: the source's own when MP3 has it, half or a quarter
    /// of it for 88.2 to 192 kHz, twice it for phone recordings (no odd
    /// resampling), else the next one up.
    static func sampleRate(for source: Double) -> Double {
        for factor in [1, 0.5, 0.25, 2] where sampleRates.contains(source * factor) { return source * factor }
        return sampleRates.first { $0 >= source } ?? 48_000
    }

    /// 256 kbps stereo, 128 mono; MP3 allows 160 at most below 32 kHz.
    static func defaultBitRate(channels: Int, sampleRate: Double) -> Int {
        min(channels == 1 ? 128_000 : 256_000, sampleRate >= 32_000 ? 320_000 : 160_000)
    }

    private let lame: OpaquePointer
    private let file: FileHandle
    private let channels: Int
    private var out = [UInt8]()

    init(url: URL, sampleRate: Double, channels: Int, bitRate: Int? = nil) throws {
        guard let lame = lame_init() else { throw JobError.encodeFailed("MP3") }
        self.lame = lame
        self.channels = channels
        lame_set_in_samplerate(lame, Int32(sampleRate))
        lame_set_out_samplerate(lame, Int32(sampleRate))
        lame_set_num_channels(lame, Int32(channels))
        lame_set_mode(lame, channels == 1 ? MONO : JOINT_STEREO)
        lame_set_brate(lame, Int32((bitRate ?? Self.defaultBitRate(channels: channels, sampleRate: sampleRate)) / 1000))
        lame_set_quality(lame, 2)
        lame_set_bWriteVbrTag(lame, 1) // the exact length and gapless playback
        lame_set_write_id3tag_automatic(lame, 0)
        do {
            guard lame_init_params(lame) >= 0 else { throw JobError.encodeFailed("MP3") }
            guard FileManager.default.createFile(atPath: url.path, contents: nil) else {
                throw JobError.encodeFailed("MP3: couldn't create the file")
            }
            file = try FileHandle(forWritingTo: url)
        } catch {
            lame_close(lame)
            throw error
        }
    }

    deinit {
        lame_close(lame)
        try? file.close()
    }

    func write(from buffer: AVAudioPCMBuffer) throws {
        let frames = Int(buffer.frameLength)
        guard frames > 0, let pcm = buffer.floatChannelData?[0] else { return }
        // LAME refuses a buffer with a sample that isn't a number; a damaged file can hold one.
        for i in 0..<(frames * channels) where !pcm[i].isFinite { pcm[i] = 0 }
        reserve(frames * 5 / 4 + 7_200) // the size lame.h asks for
        let n = channels == 1
            ? lame_encode_buffer_ieee_float(lame, pcm, pcm, Int32(frames), &out, Int32(out.count))
            : lame_encode_buffer_interleaved_ieee_float(lame, pcm, Int32(frames), &out, Int32(out.count))
        try append(n)
    }

    /// Writes what LAME still holds, then the real first frame (length, gapless
    /// information) over the empty one it started with.
    func finish() throws {
        reserve(7_200)
        try append(lame_encode_flush(lame, &out, Int32(out.count)))
        let size = lame_get_lametag_frame(lame, nil, 0)
        guard size > 0 else { return }
        reserve(size)
        guard lame_get_lametag_frame(lame, &out, out.count) == size else { return }
        try file.seek(toOffset: 0)
        try file.write(contentsOf: Data(out[0..<size]))
    }

    private func reserve(_ bytes: Int) {
        if out.count < bytes { out = [UInt8](repeating: 0, count: bytes) }
    }

    private func append(_ count: Int32) throws {
        guard count >= 0 else { throw JobError.encodeFailed("MP3 (LAME \(count))") }
        if count > 0 { try file.write(contentsOf: Data(out[0..<Int(count)])) }
    }
}
