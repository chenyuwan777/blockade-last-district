"""Build the per-level ordinary reward list from the user's verified local PCK."""
import hashlib
import json
import re
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PCK = ROOT / 'builds/植物大战僵尸杂交版 v0.34.app/Contents/Resources/pvzhybrid034.pck'

with PCK.open('rb') as f:
    header = f.read(40)
    assert header[:4] == b'GDPC' and struct.unpack_from('<I', header, 4)[0] == 4
    base, directory = struct.unpack_from('<QQ', header, 24)
    f.seek(directory)
    index = {}
    for _ in range(struct.unpack('<I', f.read(4))[0]):
        size = struct.unpack('<I', f.read(4))[0]
        name = f.read(size).rstrip(b'\0').decode()
        offset, length = struct.unpack('<QQ', f.read(16))
        f.read(20)
        index[name] = (base + offset, length)

    def read(name):
        offset, length = index[name]
        f.seek(offset)
        return f.read(length).decode('utf-8')

    def data(name):
        return json.loads(read('Asset/Config/' + name))

    banks = data('PacketBank/PacketBankResource.json')
    general = banks['GeneralPlant']['Category']
    ordinary = set(general['White']) | set(general['Original']) | set(banks['OriginalPlant']['Category']['Original'])
    excluded = {x for k, a in general.items() if k not in ('White', 'Original') for x in a}
    ordinary -= excluded
    initial = data('Save/TowerDefensePacketInit.json')
    obtained = {k for k, v in initial.items() if v and k in ordinary}
    uid_paths = {}
    for name in index:
        if name.startswith('Asset/Config/Level/TowerDefense/') and name.endswith('.tres'):
            match = re.search(r'uid="([^"]+)"', read(name).split('\n', 1)[0])
            if match:
                uid_paths[match[1]] = name
    entries, aliases, rewards, level_paths = {}, {}, {}, {}
    number = 0
    for chapter_index, chapter in enumerate(data('Level/LevelResource.json')['Adventure']['Chapter'], 1):
        for level in chapter['Level']:
            number += 1
            key = level['SaveKey']
            normal = data(f'Level/TowerDefense/Chapter{chapter_index}/{key}.json')
            entries[key] = {'number': number, 'chapter': chapter['Name'], 'available': sorted(obtained),
                            'method': normal.get('PacketBank', {}).get('Method', '')}
            aliases[key] = key
            level_paths[key] = {}
            for difficulty, uid in level['Level'].items():
                if not uid:
                    continue
                path = uid_paths[uid]
                level_paths[key][difficulty] = 'res://' + path
                # name is the stable identity used by the actual loaded level resource.
                config = read(path).rsplit('[resource]', 1)[-1]
                match = re.search(r'^name = "([^"]+)"', config, re.MULTILINE)
                name = match[1] if match else Path(path).stem
                assert name not in aliases or aliases[name] == key, (name, key)
                aliases[name] = key
            reward = normal.get('Reward', {})
            values = reward.get('RewardFirst', []) if reward.get('RewardType') == 'Packet' else []
            if isinstance(values, str):
                values = [values]
            rewards[key] = [v for v in values if v in ordinary]
            obtained.update(rewards[key])
    assert len(entries) == 170
    assert entries['Level1_1']['available'] == ['PlantSunflowerPea']
    assert 'PlantFirenut' in entries['Level1_2']['available']
    assert 'PlantSnowShroom' not in entries['Level2_5']['available']
    assert 'PlantSnowShroom' in entries['Level2_6']['available']
    assert not obtained & excluded
    packet_paths = {}
    for name in index:
        if '/Packet/' in name and name.endswith('.tres') and Path(name).stem in (ordinary | excluded):
            packet_paths[Path(name).stem] = 'res://' + name
    result = {'game': '0.34', 'levels': entries, 'aliases': aliases, 'rewards': rewards,
              'level_paths': level_paths, 'packet_paths': packet_paths,
              'ordinary': sorted(ordinary), 'excluded_challenge': sorted(excluded),
              'initial': sorted(k for k, v in initial.items() if v and k in ordinary)}

target = Path(__file__).with_name('progression.json')
target.write_text(json.dumps(result, ensure_ascii=False, separators=(',', ':')) + '\n')
print(f'{len(entries)} adventure levels; {len(aliases)} normal/difficult identities; challenge rewards excluded.')
