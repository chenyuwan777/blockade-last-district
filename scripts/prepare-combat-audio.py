"""Prepare bounded, click-free PCM from the CC0 Free Firearm Sound Library.

Requires NumPy and SciPy. Pass the downloaded archive path; only the two
explicitly named WAV files are extracted, after verifying the archive hash.
The large source archive is not part of the runtime or Git repository.
"""
from pathlib import Path
import argparse
import hashlib
import json
import subprocess
import warnings
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt, resample_poly

ROOT = Path(__file__).resolve().parents[1]
SHA256 = 'cc1ab5a99a0a365105c7c5dd783f4b0b1fe90938114d3ceec53856bfe005f7d6'
URL = 'https://opengameart.org/sites/default/files/Prepared%20SFX%20Library.7z'
SOURCES = ['Prepared SFX Library/AR-15/D_32P.wav', 'Prepared SFX Library/AR-15/D_24P.wav']
parser = argparse.ArgumentParser()
parser.add_argument('--archive', type=Path, default=ROOT/'tools/audio-source/prepared-firearms.7z')
args = parser.parse_args()
if hashlib.sha256(args.archive.read_bytes()).hexdigest() != SHA256:
    raise SystemExit('Archive checksum mismatch; do not process unknown files.')
source_dir = ROOT/'tools/audio-source'
source_dir.mkdir(parents=True, exist_ok=True)
subprocess.run(['bsdtar', '-xf', str(args.archive.resolve()), '-C', str(source_dir), *SOURCES], check=True)
source = {}
for name in SOURCES:
    path = source_dir/name
    with warnings.catch_warnings():
        warnings.simplefilter('ignore', wavfile.WavFileWarning)
        rate, data = wavfile.read(path)
    assert rate == 96000 and data.dtype == np.int32 and data.ndim == 2
    source[name] = (rate, data.astype(np.float64)/2147483648.0)

output = ROOT/'native/assets/audio'
output.mkdir(parents=True, exist_ok=True)
# Two actual AR-15 shots; the third variation changes the microphone blend
# and EQ of the first take. No synthetic random noise or pitch shifting.
manifest = {'source_page':'https://opengameart.org/node/21826', 'archive_url':URL,
            'archive_sha256':SHA256, 'license':'CC0-1.0', 'assets':[]}
for kind in ['near', 'distant']:
    filename = SOURCES[0 if kind == 'near' else 1]
    rate, stereo = source[filename]
    starts = [.693719, 5.637406, .693719] if kind == 'near' else [.538813, 3.899813, .538813]
    for index, start in enumerate(starts):
        duration = .46 if index != 2 else .43
        segment = stereo[int(start*rate):int((start+duration)*rate)]
        blend = [.65, .5, .15][index]
        mono = segment[:,0]*blend + segment[:,1]*(1-blend)
        # Remove sub-bass/DC and brittle high frequencies before downsampling.
        mono = sosfilt(butter(2, 80, 'highpass', fs=rate, output='sos'), mono)
        cutoff = (10000 if index != 2 else 8500) if kind == 'near' else 2300
        mono = sosfilt(butter(3, cutoff, 'lowpass', fs=rate, output='sos'), mono)
        mono = resample_poly(mono, 1, 2)
        mono -= mono.mean()
        fade_in = min(240, len(mono)//4)
        fade_out = 7200
        mono[:fade_in] *= np.sin(np.linspace(0, np.pi/2, fade_in))**2
        mono[-fade_out:] *= np.cos(np.linspace(0, np.pi/2, fade_out))**2
        peak = .60 if kind == 'near' else .42
        mono *= peak / np.max(np.abs(mono))
        mono[0] = mono[-1] = 0
        pcm = np.round(mono*32767).astype('<i2')
        target = output/f'rifle-{kind}-{index}.wav'
        wavfile.write(target, 48000, pcm)
        record = {'file':str(target.relative_to(ROOT)), 'source':filename, 'source_start_seconds':start,
                  'duration_seconds':len(pcm)/48000, 'left_microphone_weight':blend, 'lowpass_hz':cutoff,
                  'sha256':hashlib.sha256(target.read_bytes()).hexdigest(),
                  'peak':float(np.max(np.abs(pcm.astype(float)))/32768),
                  'rms':float(np.sqrt(np.mean((pcm.astype(float)/32768)**2))),
                  'dc':float(np.mean(pcm.astype(float)/32768))}
        assert abs(record['dc']) < .001 and record['peak'] < .631
        manifest['assets'].append(record)
        print(target.name, 'peak',round(record['peak'],4),'dc',round(record['dc'],6))
(ROOT/'scripts/combat-audio-sources.json').write_text(json.dumps(manifest,indent=2)+'\n')
