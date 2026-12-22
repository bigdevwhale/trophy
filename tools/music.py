"""Rebuild Trophy's score with FFmpeg (libvorbis). Run from any directory."""

import argparse
import json
import subprocess
import wave
from pathlib import Path
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
MUSIC = ROOT / "audio/music"
RATE = 44100
# Cue sheet in seconds for the supplied recordings. Trim the intro/outro and
# match the harmony and pulse of the two overlapping phrases.
# Values are (start, end, overlap). Re-cue if replacing a recording.
CUES = {
    "title": (15.89213, 170.29213, 4),
    "village": (2, 181.9, 4),
    "marsh": (3, 135.3, 4),
    "forest": (4.99934, 175.39934, 4),
    "manor": (42.32, 123.45, 2.05),  # G minor at 42.375 and 121.435
    "buyer": (7.8, 110.6, 4),
    "boss": (8.24, 112.55, 2.82),  # 85 BPM, four beats
    "ending": (3, 222, 0),
}


def ffmpeg(*args):
    p = subprocess.run(["ffmpeg", "-nostdin", "-hide_banner", "-nostats", "-y", *args],
                       stderr=subprocess.PIPE, text=True, errors="replace")
    if p.returncode:
        raise RuntimeError(p.stderr)
    return p.stderr


def cut(start, end):
    return (f"atrim=start_sample={round(start * RATE)}:end_sample={round(end * RATE)},"
            "asetpts=PTS-STARTPTS")


def blend(seconds):
    # Quarter-sine gains in opposite directions give sin² + cos² = 1.
    return f"acrossfade=ns={round(seconds * RATE)}:c1=qsin:c2=qsin"


def edit(name):
    a, b, x = CUES[name]
    graph = f"[0:a]aresample={RATE},aformat=channel_layouts=stereo,"
    if not x:
        return graph + cut(a, b) + f",afade=t=in:d=0.1,afade=t=out:st={b-a-5}:d=5[out]"
    if name == "boss":
        # Answer «Чья во тьме горит роса?» with the women's «Ой!» from
        # the last verse. Keep the downbeat at 56.295 and the original length.
        graph += (
            "asplit=3[verse][call][rest];"
            f"[verse]{cut(0, 54.84)}[v];"
            f"[call]{cut(95.61, 97.11)},volume=2dB,afade=t=out:st=1.20:d=0.19[c];"
            f"[rest]{cut(56.19, b)}[r];"
            f"[v][c]{blend(.08)}[vc];[vc][r]{blend(.07)},"
        )
    # Move the first x seconds to the end and overlap them with the last x.
    return graph + (
        f"asplit[body][head];[body]{cut(a+x, b)}[tail];"
        f"[head]{cut(a, a+x)}[intro];[tail][intro]{blend(x)}[out]"
    )


def measure(path):
    log = ffmpeg("-i", path, "-af", "loudnorm=print_format=json", "-f", "null", "-")
    stats = json.loads(log[log.rindex("{"):log.rindex("}")+1])
    return float(stats["input_i"]), float(stats["input_tp"])


def render(name, src, tmp):
    wav, ogg = tmp / "edit.wav", tmp / "mix.ogg"
    ffmpeg("-i", src, "-filter_complex", edit(name), "-map", "[out]",
           "-c:a", "pcm_f32le", wav)
    target = -16 if name == "boss" else -18
    loudness, _ = measure(wav)
    gain = target - loudness + .07  # measured average loss in the Vorbis pass
    bitrate = "120k" if name == "buyer" else "112k"  # VBR undershoots on sparse strings
    # Constant gain keeps the dynamics and the loop seam intact. Check *after*
    # Vorbis since a lossy encode can change both loudness and true peak.
    for _ in range(3):
        ffmpeg("-i", wav, "-af", f"volume={gain}dB", "-map_metadata", "-1",
               "-c:a", "libvorbis", "-b:a", bitrate, "-ar", str(RATE), "-ac", "2", ogg)
        loudness, peak = measure(ogg)
        print(f"{name:8} {loudness:6.2f} LUFS  {peak:6.2f} dBTP  {ogg.stat().st_size/1e6:.2f} MB",
              flush=True)
        if peak <= -1.5 and abs(target - loudness) <= .15:
            ogg.replace(MUSIC / f"{name}.ogg")
            return
        gain += min(target - loudness, -1.6 - peak)
    raise ValueError(f"{name}: check loudness and true peak")


def previews(names):
    """Audition the decoded OGG boundaries, five seconds on either side."""
    folder = ROOT / "build/music"
    folder.mkdir(parents=True, exist_ok=True)
    with wave.open(str(folder / "all-seams.wav"), "wb") as reel:
        reel.setparams((2, 2, RATE, 0, "NONE", "NONE"))
        for name in sorted(names):
            path = MUSIC / f"{name}.ogg"
            if not CUES[name][2] or not path.is_file():
                continue
            pcm = subprocess.check_output(["ffmpeg", "-v", "error", "-i", path, "-ac", "2",
                                           "-ar", str(RATE), "-f", "s16le", "-"])
            size = 5 * RATE * 4
            print(f"{reel.tell() // RATE:2d}s  {name}")
            reel.writeframes(pcm[-size:] + pcm[:size])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--previews", action="store_true",
                        help="join existing loop seams in build/music/all-seams.wav without rebuilding")
    parser.add_argument("names", nargs="*", help="track names (default: all)")
    args = parser.parse_args()
    names = args.names or CUES
    unknown = set(names) - CUES.keys()
    if unknown:
        parser.error(f"unknown tracks: {sorted(unknown)}")
    if args.previews:
        previews(names)
        return
    for name in names:
        for ext in ("wav", "mp3"):
            src = MUSIC / "src" / f"{name}.{ext}"
            if src.is_file():
                with TemporaryDirectory(dir=MUSIC / "src") as tmp:
                    render(name, src, Path(tmp))
                break
        else:
            print(f"{name}: source missing, skipped")
    total = sum(p.stat().st_size for p in MUSIC.glob("*.ogg"))
    print(f"Total: {total/1e6:.2f} MB")
    if total > 15_000_000:
        raise SystemExit("Music exceeds 15 MB")


if __name__ == "__main__":
    main()
