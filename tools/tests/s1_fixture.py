"""Recreate the shipped S1 fixture, never from the pre-cleanup game."""
import json
import shutil
import zipfile
from pathlib import Path

def install_s1_runtime(source, destination):
    game=destination/'game';game.mkdir(parents=True,exist_ok=True)
    with zipfile.ZipFile(source/'tools/tests/s1_runtime_fixture.zip') as z:z.extractall(game)
    policy=json.loads((source/'tools/policy_garden_guard.json').read_text('utf8'))
    for item in policy['files']+policy['generated_assets']:
        path=item['target'][6:];target=game/path;target.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(source/'game'/path,target)
    for folder in ['audio','fonts']:shutil.copytree(source/'game/assets'/folder,game/'assets'/folder)
    return game
