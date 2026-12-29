"""Verify the actual eleven installed streams advance, in an isolated empty Godot project
mounting ONLY our audited PCK. No track is exported, rerecorded, substituted or downloaded."""
import argparse,hashlib,json,uuid,wave
from pathlib import Path
import play_m14 as p
from m14_candidate_build import sh
from opentracks_release import tracks
from studio_guard import desktop_lock,run_guarded
from check_assets import engine_errors
DRIVER='''extends SceneTree
class QAService extends Node:
	var volume:=0.8
	var arcade_active:=false
	var desktop:=false
	func playback_muted()->bool:return false
	func active_bus()->StringName:return &"Master"
class QAHost extends Node:
	var audio:Node
func _initialize()->void:call_deferred("check")
func check()->void:
	var out=OS.get_environment("GG_PACKED_MUSIC_PROOF")
	if not "--test-user" in OS.get_cmdline_user_args() or not out.is_absolute_path():quit(3);return
	var spec=JSON.parse_string(FileAccess.get_file_as_string(out.path_join("inputs.json")))
	var data=[]
	if not ProjectSettings.load_resource_pack(spec.pck,true):quit(4);return
	var ok:=true
	var player:=AudioStreamPlayer.new()
	root.add_child(player)
	for row in spec.tracks:
		var stream:=ResourceLoader.load(row.file,"AudioStreamMP3",ResourceLoader.CACHE_MODE_IGNORE) as AudioStreamMP3
		var evidence={"id":row.id,"mode":row.mode,"resource":row.file,"identity":false,"progress":0.0,"duration":0.0}
		if stream!=null:
			var digest=HashingContext.new()
			digest.start(HashingContext.HASH_SHA256)
			digest.update(stream.data)
			evidence.identity=digest.finish().hex_encode()==row.sha256
			evidence.duration=stream.get_length()
			player.stream=stream;player.play()
			var at=player.get_playback_position()
			await create_timer(0.32).timeout
			evidence.progress=player.get_playback_position()-at
			ok=ok and evidence.identity and evidence.duration>0.4 and player.playing and evidence.progress>0.05
			player.stop()
		else:ok=false
		data.append(evidence)
	var script=load("res://scripts/garden_guard/m14/generated/core/m11_audio_bank.gd")
	var effects=[]
	if script==null:ok=false
	else:
		var bank=script.new()
		root.add_child(bank)
		ok=ok and bank.ready_bank and bank.clips.size()==spec.expected_pcm.size()
		for key in spec.expected_pcm:
			var clip=bank.clips.get(key)
			var row={"id":key,"valid":false,"frames":0}
			if clip is AudioStreamWAV:
				var digest=HashingContext.new()
				digest.start(HashingContext.HASH_SHA256);digest.update(clip.data)
				row.frames=clip.data.size()/2
				row.valid=clip.mix_rate==24000 and not clip.stereo and clip.format==AudioStreamWAV.FORMAT_16_BITS and row.frames==int(spec.expected_pcm[key].frames) and digest.finish().hex_encode()==spec.expected_pcm[key].sha256
			ok=ok and row.valid
			effects.append(row)
		bank.queue_free()
	var corgi=[]
	var motion_script=load("res://scripts/garden_guard/m14/generated/core/m12_corgi_view.gd")
	if motion_script==null:ok=false
	else:
		var holder=QAHost.new()
		holder.audio=QAService.new();holder.add_child(holder.audio);root.add_child(holder)
		var motion=motion_script.new();root.add_child(motion);motion.app_ref=holder
		for key in spec.corgi_pcm:
			motion.foley(str(key))
			var node=motion.audio_player
			var clip=node.stream if is_instance_valid(node) else null
			var row={"id":key,"frames":0,"valid":false,"playing":false}
			if clip is AudioStreamWAV:
				var digest=HashingContext.new()
				digest.start(HashingContext.HASH_SHA256);digest.update(clip.data)
				row.frames=clip.data.size()/2
				row.playing=node.playing
				row.valid=node.playing and motion.stats["sfx_"+key]==1 and not clip.stereo and clip.mix_rate==24000 and clip.format==AudioStreamWAV.FORMAT_16_BITS and row.frames==int(spec.corgi_pcm[key].frames) and digest.finish().hex_encode()==spec.corgi_pcm[key].sha256
			ok=ok and row.valid
			corgi.append(row)
		motion.queue_free();holder.queue_free()
	var receipt=FileAccess.open(out.path_join("actual.json"),FileAccess.WRITE)
	if receipt==null:quit(5);return
	receipt.store_string(JSON.stringify({"ok":ok,"streams":data,"verified_combat_clips":effects,"actual_corgi_foley":corgi,"driver":AudioServer.call("get_driver_name") if AudioServer.has_method("get_driver_name") else "Dummy (invoked)","scope":"packed stream load, identity and actual transport; no sound captured; not per-scene listening"}, "  "));receipt.close()
	quit(0 if ok else 1)
'''
def probe(stage):
    stage=p.clean(stage); packages=list(stage.glob('*/GardenGuardCandidateM14.pck'))
    if stage.is_relative_to(p.R) or len(packages)!=1:raise ValueError('independent candidate only')
    pack=packages[0];proof=p.read(stage/'evidence/actual-packed-files.json')
    if not proof.get('ok') or proof.get('pck_sha256')!=sh(pack):raise ValueError('unaudited package')
    e=stage/'evidence'/('packed-bgm-'+uuid.uuid4().hex);e.mkdir()
    bare=e/'empty project';bare.mkdir()
    (bare/'project.godot').write_text('config_version=5\n[application]\nconfig/name="M14 isolated packed media probe"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n','utf8')
    (bare/'verify.gd').write_text(DRIVER,'utf8')
    original=p.R/'game/tests/m11_fx_audio'
    offsets=p.read(original/'manifest.json')['clips'];expected={}
    with wave.open(str(original/'one_shots.wav'),'rb') as pcm:
        if (pcm.getnchannels(),pcm.getsampwidth(),pcm.getframerate())!=(1,2,24000):raise ValueError('approved PCM origin changed')
        for key,row in offsets.items():
            pcm.setpos(row['start']);data=pcm.readframes(row['frames'])
            if len(data)!=2*row['frames']:raise ValueError('invalid origin slice')
            expected[key]=dict(frames=row['frames'],sha256=hashlib.sha256(data).hexdigest())
    if len(expected)!=31:raise ValueError('expected the 31 approved effects')
    corgi={}
    for key in ('bite','paw'):
        with wave.open(str(p.R/'game/tests/m12_corgi'/(key+'.wav')),'rb') as f:
            if (f.getnchannels(),f.getsampwidth(),f.getframerate())!=(1,2,24000):raise ValueError('approved corgi origin changed')
            frames=f.getnframes();corgi[key]=dict(frames=frames,sha256=hashlib.sha256(f.readframes(frames)).hexdigest())
    rows=tracks();p.write_json(e/'inputs.json',dict(pck=pack.as_posix(),expected_pcm=expected,corgi_pcm=corgi,tracks=[{k:r[k] for k in ('id','mode','file','sha256')} for r in rows]))
    env=p.isolated(e);env['GG_PACKED_MUSIC_PROOF']=str(e)
    with desktop_lock():
        if not p.idle():raise RuntimeError('another game is active')
        rc=run_guarded([p.engine(),'--headless','--audio-driver','Dummy','--log-file',str(e/'godot.log'),'--path',str(bare),'--script','res://verify.gd','--','--test-user'],env=env,cwd=bare,logfile=e/'stdout.log',timeout=55)
        if not p.idle():raise RuntimeError('probe did not exit')
    observed=p.read(e/'actual.json') if (e/'actual.json').exists() else {}
    errors,notes=engine_errors('\n'.join(x.read_text('utf8',errors='replace') for x in e.glob('*.log')))
    r=dict(exit_code=rc,errors=errors,notes=notes,pck_sha256=proof['pck_sha256'],streams=len(observed.get('streams',[])),ok=rc==0 and not errors and observed.get('ok') and len(observed.get('streams',[]))==11 and len(observed.get('verified_combat_clips',[]))==31 and len(observed.get('actual_corgi_foley',[]))==2,corgi=len(observed.get('actual_corgi_foley',[])),effects=len(observed.get('verified_combat_clips',[])))
    p.write_json(e/'verification.json',r);print(e,r)
    if not r['ok']:raise RuntimeError('pack stream check failed; see evidence')
if __name__=='__main__':
    a=argparse.ArgumentParser(description=__doc__);a.add_argument('stage',type=Path);probe(a.parse_args().stage)

