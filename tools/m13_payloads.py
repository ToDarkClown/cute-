"""Materialize native resources from canonical JSON and gzip witnesses without editor/export.
Text properties carry standard hexadecimal bytes, so opaque binary data cannot be mistaken
for embedded natural-language metadata. Runtime takes the exact same gzip byte stream."""
import argparse,gzip,json
from m13_maps import OUT,h,verify_or_write
def tres(b,gz):
    return ('[gd_resource type="Resource" load_steps=2 format=3]\n[ext_resource type="Script" path="res://scripts/garden_guard/m13/packed_json.gd" id="1"]\n[resource]\nscript = ExtResource("1")\n'+f'payload_format = 2\nlength = {len(b)}\npayload_sha256 = "{h(b)}"\ngzip_length = {len(gz)}\ngzip_sha256 = "{h(gz)}"\ngzip_hex = "'+gz.hex()+'"\n').encode('utf8')
def build(write=False):
    b=(OUT/'catalog.json').read_bytes();d=json.loads(b)
    # Constants and portable archive are written together and refuse stale registration.
    import io
    buf=io.BytesIO()
    with gzip.GzipFile(fileobj=buf,mode='wb',mtime=0,compresslevel=6) as z:z.write(b)
    zipped=buf.getvalue()
    verify_or_write(OUT/'catalog.tres',tres(b,zipped),write)
    verify_or_write(OUT/'catalog_stamp.gd',('extends RefCounted\nconst SHA256 = "'+h(b)+'"\nconst GZIP_SHA256 = "'+h(zipped)+'"\n').encode(),write)
    for gid,row in d['maps'].items():
        name=gid+'.map.gz';gz=(OUT/'maps'/name).read_bytes();raw=gzip.decompress(gz)
        if h(raw)!=row['map_sha256'] or h(gz)!=row['compressed_sha256'] or len(raw)!=row['bytes']:raise ValueError(gid)
        verify_or_write(OUT/'maps'/(gid+'.tres'),tres(raw,gz),write)
    print(len(d['maps']),'export-native maps; compiled catalogue',h(b),'payload format 2, exact gzip bytes')
if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--write',action='store_true');build(parser.parse_args().write)
