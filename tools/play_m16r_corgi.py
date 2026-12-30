"""Five controlled Corgi forms in one foreground Godot; never opens the player save."""
from pathlib import Path
from uuid import uuid4
import json
from html import escape
from check_assets import engine_errors
from play_level import idle
from play_m14 import engine,isolated,write_json
from studio_guard import desktop_lock,run_guarded
ROOT=Path(__file__).resolve().parents[1]
def write_sheet(dst, result):
    """Link unaltered raw viewport PNGs; never crop, recolor or generate QA evidence."""
    shots={i["name"]:i for i in result.get("screens",[])}
    def tile(name):
        if name not in shots:return "<td>—</td>"
        row=shots[name];safe=escape(name,quote=True)
        return f'<td><a href="{safe}"><img src="{safe}" alt="{safe}"></a><br>{escape(str(row["clip"]))} · {int(row["frame"])}</td>'
    groups=[("E0 · 尺寸 A/B",["00-E0-before.png","00-E0-after.png"])]
    for idx,title in enumerate(("基础 · 撕咬/挥爪","反撞 E1 · 肩撞","反撞 E2 · 道路叶波","护卫 E1 · 盾击","护卫 E2 · 重盾猛击")):
        stem=f"{idx:02d}"
        groups.append((title,[f"{stem}-idle.png",f"{stem}-1x-3-prepare.png",f"{stem}-1x-3-contact.png",f"{stem}-1x-3-recover.png",f"{stem}-down.png",f"{stem}-restore.png"]))
    rows="".join("<tr><th>"+escape(label)+"</th>"+"".join(tile(x) for x in names)+"</tr>" for label,names in groups)
    (dst/"index.html").write_text('<!doctype html><meta charset="utf-8"><title>柯基动作对照</title><style>body{font:15px system-ui;background:#f6f1e4;color:#493c2c}td,th{padding:4px;border-bottom:1px solid #aa9979}img{width:13vw;max-width:240px}</style><h1>柯基五态 · 原生实窗</h1><p>点击图像打开原始截图。E0 首行只比较等比尺寸；其余各行依次为待机、发力、命中、收势、倒地、恢复。恢复为图带回放，不代表自然复活。实控直线靶场，不是自然通关。</p><table>'+rows+'</table>',encoding="utf-8")

def main():
    with desktop_lock():
        if not idle():raise RuntimeError("Close the running Godot/game first. No lab was started.")
        dst=ROOT/"tmp/checks"/("m16r-corgi-native-"+uuid4().hex)
        dst.mkdir();env=isolated(dst);env["GG_M16R_ARENA"]=str(dst)
        args=[engine(),"--path",str(ROOT/"game"),"--accessibility","disabled","--resolution","980x540","--log-file",str(dst/"godot.log"),"--script","res://tests/m16r_corgi_arena.gd","--",str(dst/"arena.json"),"--test-user","--m16r-visual"]
        write_json(dst/"launch.json",{"mode":"controlled native comparison","args":args});print(dst,flush=True)
        try:rc=run_guarded(args,env=env,logfile=dst/"engine.log",timeout=110,cwd=ROOT/"game")
        except Exception as e:
            write_json(dst/"stopped.json",{"error":str(e),"idle":idle()});raise
        out=dst/"arena.json";data=json.loads(out.read_text("utf-8")) if out.exists() else {}
        errors,notes=engine_errors("\n".join(p.read_text("utf-8",errors="replace") for p in dst.glob("*.log")))
        v={"exit":rc,"idle":idle(),"checks":data.get("assertions"),"failures":data.get("failures"),"screens":len(data.get("screens",[])),"native_hits":len(data.get("hits",[])),"errors":errors,"notes":notes}
        if data:write_sheet(dst,data)
        v["ok"]=len(data.get("hits",[]))==45 and len(data.get("screens",[]))>=50 and not rc and v["idle"] and not errors and not v["failures"]
        write_json(dst/"verdict.json",v);print(v,flush=True);return int(not v["ok"])
if __name__=="__main__":raise SystemExit(main())
