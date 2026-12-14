"""Package original PNG IDAT streams with measured times, no image edits."""
from pathlib import Path
import json, struct, zlib
SIGNATURE=b"\x89PNG\r\n\x1a\n"
def chunks(data):
    assert data.startswith(SIGNATURE)
    k=8
    while k<len(data):
        n=struct.unpack(">I",data[k:k+4])[0]
        tag=data[k+4:k+8]
        payload=data[k+8:k+8+n]
        crc=struct.unpack(">I",data[k+8+n:k+12+n])[0]
        assert crc==zlib.crc32(tag+payload)
        yield tag,payload
        k+=12+n

def emit(tag,payload):
    return struct.pack(">I",len(payload))+tag+payload+struct.pack(">I",zlib.crc32(tag+payload))

def make(out,times,first,last,destination):
    frames=[]
    for i in range(first,last):
        data=(out/("frame%04d.png"%i)).read_bytes()
        if frames and frames[-1][1]==data:continue
        frames.append((times[i],data))
    header=next(chunks(frames[0][1]))[1]
    w,h=struct.unpack(">II",header[:8])
    buf=bytearray(SIGNATURE+emit(b'IHDR',header)+emit(b'acTL',struct.pack(">II",len(frames),0)))
    seq=0
    total=0
    for i,(start,data) in enumerate(frames):
        end=frames[i+1][0] if i+1<len(frames) else times[last-1]+.075
        elapsed=max(1,round(1000*(end-times[first]))-total)
        total+=elapsed
        buf.extend(emit(b'fcTL',struct.pack(">IIIIIHHBB",seq,w,h,0,0,elapsed,1000,0,0)))
        seq+=1
        parts=list(chunks(data))
        assert parts[0]==(b'IHDR',header)
        image=b''.join(p for tag,p in parts if tag==b'IDAT')
        zlib.decompress(image)
        if i==0:buf.extend(emit(b'IDAT',image))
        else:
            buf.extend(emit(b'fdAT',struct.pack(">I",seq)+image))
            seq+=1
    buf.extend(emit(b'IEND',b''))
    assert len([tag for tag,p in chunks(bytes(buf)) if tag==b'fcTL'])==len(frames)
    (out/destination).write_bytes(buf)
    print(destination,len(frames),'distinct frames',total,'ms',len(buf),'bytes')
def mux(out):
    sample=json.loads((out/'result.json').read_text('utf8'))
    times=[r['s'] for r in sample['frames']]
    make(out,times,0,len(times),'full.apng')
    first=next(i for i,t in enumerate(times) if t>=sample['start']-2.0)
    make(out,times,first,len(times),'walk.apng')
