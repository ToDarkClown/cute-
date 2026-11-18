"""Install the pre-S3 complete S2 snapshot, including its own model and views."""
import zipfile
def install_s2_runtime(source,destination):
    with zipfile.ZipFile(source/'tools/tests/s2_runtime_fixture.zip') as archive:
        for item in archive.infolist():
            if item.filename.startswith('/') or '..' in item.filename.split('/'):raise ValueError('Unsafe frozen fixture')
        archive.extractall(destination)
    return destination/'game'
