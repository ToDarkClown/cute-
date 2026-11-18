"""Build and verify S5 1.4.1 from a stable copy of the project."""
import shutil
import time

from export_s3 import ROOT, sources
from package_s5_multilane import main
from run_s5_runtime import run

if __name__ == '__main__':
    workspace = ROOT / 'game'
    project = ROOT / 'tmp' / ('s5_arcade_snapshot_' + str(time.time_ns())) / 'game'
    before = sources(workspace)
    shutil.copytree(workspace, project)
    assert sources(project) == before, 'Project changed while creating the release snapshot'
    run('s5_arcade_deluxe_test', True, extra=['--preview'], timeout=120, project=project)
    main(arcade=True, project=project)
