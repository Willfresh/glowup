"""Mixage GlowUp : voix off + musique (atténuée sous la voix) + bruitages calés sur le film,
normalisé à -14 LUFS → out/mix.m4a, puis assemblage avec out/frames.mp4 → out/GlowUp_pub_site_9x16.mp4."""
import os, subprocess, pathlib

HERE = pathlib.Path(__file__).parent.resolve()
A = HERE / 'audio'
OUT = HERE / 'out'
OUT.mkdir(exist_ok=True)
DUR = float(os.environ.get('DUR', '59'))

# Mêmes instants que VO dans film.html
VOICE = [('v1', .45), ('v2', 2.75), ('v3', 6.35), ('v4', 10.35), ('v5', 12.55), ('v6', 17.3), ('v7', 22.4),
         ('v8', 26.0), ('v9', 29.6), ('v10', 33.6), ('v11', 38.3), ('v12', 41.7), ('v13', 48.6)]

# (bruitage, instant, volume)
SFX = [
    ('pop_light', .02, .8), ('whoosh_trans', .5, .5), ('pop_bubble', .9, .6),
    ('whoosh_fast', 2.25, .6), ('pop_bubble', 3.0, .6), ('pop_bubble', 3.45, .6), ('pop_bubble', 3.9, .6),
    ('whoosh_fast', 5.6, .6), ('pop_bubble', 6.15, .4), ('pop_bubble', 6.4, .4), ('pop_bubble', 6.65, .4),
    ('click_ui', 8.8, .6),
    ('whoosh_fast', 9.75, .7), ('impact', 10.15, .7), ('positive', 10.55, .35),
    ('whoosh_trans', 12.1, .55), ('pop_bubble', 12.75, .7), ('pop_bubble', 13.43, .7), ('pop_bubble', 13.87, .7),
    ('pop_bubble', 14.59, .7), ('pop_bubble', 15.05, .7),
    ('whoosh_trans', 16.9, .35), ('pop_light', 18.92, .8), ('pop_light', 20.2, .8), ('pop_light', 21.0, .8),
    ('whoosh_trans', 21.95, .5), ('click_select', 23.0, .7), ('click_select', 24.4, .7),
    ('whoosh_fast', 25.2, .6), ('click_ui', 27.1, .6), ('click_select', 27.8, .7), ('success', 28.45, .75),
    ('whoosh_fast', 28.8, .55), ('pop_bubble', 29.9, .7), ('pop_light', 30.7, .5), ('pop_bubble', 31.5, .7),
    ('whoosh_fast', 32.65, .55), ('pop_light', 33.8, .6), ('pop_light', 34.12, .6), ('pop_light', 34.44, .6),
    ('click_ui', 36.4, .7), ('click_ui', 36.9, .7), ('click_ui', 37.4, .7),
    ('whoosh_fast', 37.55, .55), ('pop_light', 38.45, .6),
    ('whoosh_trans', 41.2, .5), ('pop_bubble', 43.7, .7), ('pop_bubble', 44.4, .7), ('pop_bubble', 45.2, .7),
    ('whoosh_trans', 46.8, .5), ('whoosh_fast', 48.35, .6), ('impact', 48.85, .6), ('pop_light', 49.35, .7),
    ('pop_bubble', 49.6, .5), ('pop_bubble', 49.75, .5), ('click_ui', 53.8, .8), ('positive', 54.0, .5),
]


def main():
    inputs, filters = [], []
    inputs += ['-i', str(A / 'raw' / 'music.mp3')]
    filters.append(f'[0:a]atrim=0:{DUR},asetpts=N/SR/TB,volume=0.42,afade=t=in:d=0.6,afade=t=out:st={DUR - 2.4}:d=2.4[music]')
    vl = []
    for i, (vid, t) in enumerate(VOICE):
        inputs += ['-i', str(A / f'{vid}.mp3')]
        idx = len(inputs) // 2 - 1
        ms = int(t * 1000)
        filters.append(f'[{idx}:a]aresample=48000,volume=1.6,adelay={ms}|{ms}[vo{i}]')
        vl.append(f'[vo{i}]')
    filters.append(f'{"".join(vl)}amix=inputs={len(vl)}:normalize=0,apad=whole_dur={DUR}[voice]')
    filters.append('[voice]asplit=2[voice1][voicekey]')
    filters.append('[music][voicekey]sidechaincompress=threshold=0.03:ratio=6:attack=40:release=450[musicduck]')
    sl = []
    for i, (name, t, vol) in enumerate(SFX):
        inputs += ['-i', str(A / 'raw' / f'{name}.mp3')]
        idx = len(inputs) // 2 - 1
        ms = int(t * 1000)
        filters.append(f'[{idx}:a]aresample=48000,volume={vol * .55},adelay={ms}|{ms}[s{i}]')
        sl.append(f'[s{i}]')
    filters.append(f'{"".join(sl)}amix=inputs={len(sl)}:normalize=0[sfx]')
    filters.append(f'[musicduck][voice1][sfx]amix=inputs=3:normalize=0,atrim=0:{DUR},loudnorm=I=-14:TP=-1.5:LRA=11[out]')
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', *inputs, '-filter_complex', ';'.join(filters),
                    '-map', '[out]', '-ar', '48000', '-c:a', 'aac', '-b:a', '192k', str(OUT / 'mix.m4a')], check=True)
    print('mix ok')
    frames = OUT / 'frames.mp4'
    if frames.exists():
        final = OUT / 'GlowUp_pub_site_9x16.mp4'
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', str(frames), '-i', str(OUT / 'mix.m4a'),
                        '-map', '0:v', '-map', '1:a', '-c:v', 'copy', '-c:a', 'copy', '-shortest',
                        '-movflags', '+faststart', str(final)], check=True)
        print('final ok', final)


main()
