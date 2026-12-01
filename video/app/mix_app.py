"""Mixage de la pub de l'appli GlowUp : « Overdue » (kontraa, Pixabay) + voix off (Vivienne) + bruitages Mixkit,
la musique s'efface un peu sous la voix, normalisé à -14 LUFS → out/mix.m4a,
puis assemblage avec out/frames.mp4 → out/GlowUp_pub_appli_9x16.mp4."""
import os, subprocess, pathlib

HERE = pathlib.Path(__file__).parent.resolve()
A = HERE / 'audio'
RAW = HERE.parent / 'audio' / 'raw'
OUT = HERE / 'out'
OUT.mkdir(exist_ok=True)
DUR = float(os.environ.get('DUR', '66'))
BEAT, T0 = .5444, .07
B = lambda n: T0 + n * BEAT

# Mêmes instants que VO dans film_app.html
VOICE = [('v1', .35), ('v2', 2.6), ('v3', 4.9), ('v4', 11.2), ('v5', 17.7), ('v6', 22.2), ('v7', 26.5), ('v8', 30.8),
         ('v9', 35.1), ('v10', 39.5), ('v11', 43.9), ('v12', 55.2), ('v13', 61.3)]

# (bruitage, instant, volume)
SFX = [
    ('pop_light', .05, .5), ('whoosh_trans', 2.15, .35),
    ('whoosh_fast', 2.79, .25), ('whoosh_fast', 3.34, .25), ('whoosh_fast', 3.88, .25),
    ('whoosh_trans', 4.43, .55),
    ('pop_bubble', B(10), .6), ('pop_bubble', B(11), .6), ('pop_bubble', B(12), .6),
    ('whoosh_fast', 6.75, .55), ('whoosh_trans', 7.0, .3), ('impact', B(16), .55), ('positive', B(16) + .05, .3),
    ('whoosh_fast', 10.96, .6), ('pop_bubble', B(20.5), .5), ('pop_bubble', B(21), .5), ('pop_bubble', B(21.5), .5),
    ('whoosh_trans', 13.14, .4), ('pop_light', B(25), .7), ('pop_light', B(25.5), .7), ('pop_light', B(26), .8),
    ('whoosh_trans', 15.31, .4), ('pop_bubble', 15.75, .45), ('pop_bubble', 16.0, .45), ('pop_bubble', 16.25, .55), ('click_ui', 16.95, .7),
    ('whoosh_fast', 17.45, .6), ('whoosh_trans', 18.6, .35), ('pop_bubble', 19.2, .55), ('whoosh_trans', B(35), .35),
    ('click_select', B(36), .7), ('click_select', B(37), .75),
    ('whoosh_fast', 21.85, .6), ('pop_bubble', B(41), .6), ('pop_bubble', B(42), .5), ('click_ui', B(43), .75),
    ('whoosh_trans', 23.6, .3), ('success', B(46), .75),
    ('positive', 26.2, .45), ('pop_light', B(49), .6), ('pop_light', B(50), .6), ('pop_light', B(51), .6),
    ('pop_light', B(52), .6), ('pop_light', B(53), .6),
    ('whoosh_fast', 30.4, .6), ('pop_bubble', B(57), .7), ('pop_bubble', B(59), .7), ('pop_bubble', B(61), .7), ('pop_light', B(62.5), .6),
    ('whoosh_fast', 34.85, .65), ('pop_light', B(65), .55), ('pop_light', B(65.5), .55), ('pop_light', B(66), .6),
    ('click_ui', B(68), .5), ('whoosh_trans', 37.55, .35), ('pop_bubble', B(70), .6),
    ('whoosh_fast', 39.15, .6), ('whoosh_trans', B(76), .6),
    ('whoosh_fast', 43.5, .6), ('pop_bubble', B(81), .6), ('positive', B(81.5), .4),
    ('whoosh_trans', 46.0, .4), ('pop_light', B(85.5), .6), ('pop_light', B(86), .5), ('pop_light', B(86.5), .5),
    ('whoosh_trans', 47.95, .5), ('whoosh_fast', 53.2, .45), ('impact', 54.3, .35),
    ('pop_light', 55.3, .5), ('whoosh_trans', 56.6, .45), ('click_ui', 60.5, .8),
    ('impact', B(110), .5), ('positive', 62.1, .45),
]


def main():
    inputs, filters = [], []
    inputs += ['-i', str(A / 'overdue.mp3')]
    filters.append(f'[0:a]atrim=0:{DUR},asetpts=N/SR/TB,aresample=48000,volume=0.62,afade=t=out:st={DUR - 1.6}:d=1.6[music]')
    vl = []
    for i, (vid, t) in enumerate(VOICE):
        inputs += ['-i', str(A / f'{vid}.mp3')]
        idx = len(inputs) // 2 - 1
        ms = int(t * 1000)
        filters.append(f'[{idx}:a]aresample=48000,volume=1.7,adelay={ms}|{ms}[vo{i}]')
        vl.append(f'[vo{i}]')
    filters.append(f'{"".join(vl)}amix=inputs={len(vl)}:normalize=0,apad=whole_dur={DUR}[voice]')
    filters.append('[voice]asplit=2[voice1][voicekey]')
    filters.append('[music][voicekey]sidechaincompress=threshold=0.035:ratio=4:attack=30:release=400[musicduck]')
    sl = []
    for i, (name, t, vol) in enumerate(SFX):
        inputs += ['-i', str(RAW / f'{name}.mp3')]
        idx = len(inputs) // 2 - 1
        ms = int(t * 1000)
        filters.append(f'[{idx}:a]aresample=48000,volume={vol * .5},adelay={ms}|{ms}[s{i}]')
        sl.append(f'[s{i}]')
    filters.append(f'{"".join(sl)}amix=inputs={len(sl)}:normalize=0[sfx]')
    filters.append(f'[musicduck][voice1][sfx]amix=inputs=3:normalize=0,atrim=0:{DUR},loudnorm=I=-14:TP=-1.5:LRA=11[out]')
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', *inputs, '-filter_complex', ';'.join(filters),
                    '-map', '[out]', '-ar', '48000', '-c:a', 'aac', '-b:a', '192k', str(OUT / 'mix.m4a')], check=True)
    print('mix ok')
    frames = OUT / 'frames.mp4'
    if frames.exists():
        final = OUT / 'GlowUp_pub_appli_9x16.mp4'
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', str(frames), '-i', str(OUT / 'mix.m4a'),
                        '-map', '0:v', '-map', '1:a', '-c:v', 'copy', '-c:a', 'copy', '-shortest',
                        '-movflags', '+faststart', str(final)], check=True)
        print('final ok', final)


main()
