# Compresses the music for the browser build: assets/audio/mus_*.wav -> assets/audio/web/*.ogg
import soundfile as sf, os, sys
os.makedirs('assets/audio/web', exist_ok=True)
for n in ['mus_a_calm','mus_a_hot','mus_b_calm','mus_b_hot','mus_boss']:
    x, sr = sf.read(f'assets/audio/{n}.wav', dtype='float32')
    with sf.SoundFile(f'assets/audio/web/{n}.ogg', 'w', sr, x.shape[1], format='OGG', subtype='VORBIS', compression_level=0.5) as f:
        for i in range(0, len(x), 65536): f.write(x[i:i+65536])
    y, _ = sf.read(f'assets/audio/web/{n}.ogg'); print(n, len(x) == len(y), os.path.getsize(f'assets/audio/web/{n}.ogg') // 1024, 'KB')
