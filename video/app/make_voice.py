"""Génère la voix off phrase par phrase (edge-tts, voix neuronale féminine)
et écrit leurs durées dans audio/voice_durations.json."""
import asyncio, json, os, subprocess

import edge_tts

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, 'audio')
os.makedirs(OUT, exist_ok=True)
VOICE = os.environ.get('VO_VOICE', 'fr-FR-DeniseNeural')


async def main():
    lines = json.load(open(os.path.join(HERE, 'voiceover.json'), encoding='utf-8'))
    durations = {}
    for line in lines:
        path = os.path.join(OUT, f"{line['id']}.mp3")
        tts = edge_tts.Communicate(line['text'], VOICE, rate=os.environ.get('VO_RATE', '+6%'), pitch='+0Hz')
        await tts.save(path)
        out = subprocess.run(
            ['ffprobe', '-v', 'error', '-show_entries', 'format=duration',
             '-of', 'default=nw=1:nk=1', path], capture_output=True, text=True)
        durations[line['id']] = round(float(out.stdout.strip()), 3)
        print(line['id'], durations[line['id']], line['text'])
    json.dump(durations, open(os.path.join(OUT, 'voice_durations.json'), 'w'), indent=1)


asyncio.run(main())
