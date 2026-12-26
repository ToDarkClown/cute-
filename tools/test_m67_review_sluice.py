"""Review plumbing regression, without engine or fabricated recorded QA success."""
from pathlib import Path
import json,os,time,unittest
from unittest.mock import patch
from m67_review_receipts import BASE,read_batch,batch_cache_key,supplemental_stamp
from m67_sluice_qa import LABEL

class TestReviewerSluice(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.file=BASE/"batch-1798202040926876400"/"m67_qa_runner.json"
        if not cls.file.is_file():
            raise unittest.SkipTest("Original G143 horizon receipt is a local QA artifact")
    def test_preserve_original_and_project_only_qualification(self):
        p=self.file
        original=p.read_bytes(); raw=json.loads(original)
        q=next(x for x in raw["results"] if x["tag"]=="G143-C")
        self.assertEqual(q["gate_failures"],[LABEL])
        proof={"original":"unit-only original","independent_proof":"unit-only supplemental","observed_switch_waves":[]}
        # Unit test of propagation only. This mock is never stored as an actual
        # QA receipt and does not assert that a real switch occurred.
        def mocked_projection(folder,e):
            self.assertEqual(folder,p.parent)
            return {**e,"technical_pass":True,"gate_failures":[],"original_gate_failures":[LABEL],"qualification_resolution":proof} if e["tag"]=="G143-C" else e
        with patch("m67_review_receipts.valid_projection",side_effect=mocked_projection):
            out=read_batch.__wrapped__(str(p),())
        row=out["G143"]
        self.assertEqual(row["qualification"][0]["qualification_resolution"],proof)
        self.assertEqual(row["qualification"][0]["original_gate_failures"],[LABEL])
        self.assertFalse(row["qualification"][0]["original_technical_pass"])
        self.assertTrue(row["qualification"][0]["technical_pass"])
        self.assertEqual(row["engine_load"][0]["failures"],[LABEL])
        self.assertFalse(row["engine_load"][0]["technical_pass"])
        self.assertEqual(p.read_bytes(),original)
        # A projected qualification may be technically resolved yet stale.
        from m67_review import receipt_groups
        j=next(x for x in json.loads((p.parent/"manifest.json").read_bytes())["jobs"] if x["tag"]=="G143-C")
        eff=json.loads(Path(j["effective_path"]).read_bytes())
        base={"candidate_id":eff["candidate_id"]};r={"effective_id":eff["effective_id"],"effective":eff,"profile":"C"}
        with patch("m67_qa_build.model_build",return_value={"sha256":row["qualification"][0]["build_sha"]}):
            live=receipt_groups(row,base,r,eff["m67"])
        self.assertTrue(live["qualification"][0]["technical_pass"])
        self.assertEqual([v.get("outcome") for v in live["routine"]],[v.get("outcome") for v in row.get("model",[]) if v.get("category")=="routine"])
        with patch("m67_qa_build.model_build",return_value={"sha256":"test-stale-model-build"}):
            stale=receipt_groups(row,base,r,eff["m67"])
        self.assertFalse(stale["qualification"])
        self.assertTrue(any(v.get("qualification_resolution")==proof and not v["matched_current"] for v in stale["historic"]))
        with patch("m67_review_receipts.valid_projection",side_effect=lambda folder,e:e):
            unproved=read_batch.__wrapped__(str(p),())["G143"]["qualification"][0]
        self.assertFalse(unproved["technical_pass"])
        self.assertNotIn("qualification_resolution",unproved)
    def test_supplement_cache_invalidates_start_finish_probe(self):
        scope=BASE.parent/("review-sluice-cache-unit-"+str(time.time_ns()))
        scope.mkdir()
        keys=("APPDATA","LOCALAPPDATA","TEMP","TMP")
        for k in keys:
            z=scope/k;z.mkdir()
        with patch.dict(os.environ,{k:str(scope/k) for k in keys}), patch("m67_review_receipts.model_build",return_value={"sha256":"unit-initial"}):
            f=scope/"sluice-extended-G143-C.json"
            a=supplemental_stamp(scope)
            f.write_text('{"start":"initial","finish":null}',"utf8");b=supplemental_stamp(scope)
            f.write_text('{"start":"initial","finish":"initial"}',"utf8");c=supplemental_stamp(scope)
            self.assertNotEqual(a,b);self.assertNotEqual(b,c)
        with patch("m67_review_receipts.model_build",return_value={"sha256":"unit-new-probe"}):
            self.assertNotEqual(c,supplemental_stamp(scope))
    def test_real_direct_tail_original_and_natural_results(self):
        f=BASE/"batch-1798202111688614200"/"m67_qa_runner.json"
        if not f.is_file():self.skipTest("Actual G278/G300 signed direct queue receipt not present")
        original=f.read_bytes();raw=json.loads(original)
        out=read_batch.__wrapped__(str(f),())
        for gid,wave,signed,all_births in (("G278",5,130,169),("G300",6,133,159)):
            e=next(r for r in raw["results"] if r["level"]==gid)
            row=out[gid];q=row["qualification"][0]
            self.assertFalse(e["technical_pass"])
            self.assertTrue(q["technical_pass"])
            self.assertEqual(q["original_gate_failures"],e["gate_failures"])
            self.assertEqual(row["engine_load"][0]["failures"],e["gate_failures"])
            res=q["qualification_resolution"]
            x=res["direct_tail_witness"][0]
            self.assertEqual((x["wave"],x["direct_count"],x["signed_direct_tail"],x["actual_direct_tail"],x["all_births_tail"]),(wave,21,signed,signed,all_births))
            self.assertEqual([r.get("outcome") for r in e["runs"]],[r.get("outcome") for r in row["model"]])
        self.assertEqual(f.read_bytes(),original)
    def test_real_extended_sluice_and_independent_native_tour(self):
        from m67_review_receipts import read_native, ROOT
        p=self.file.parent/"sluice-extended-G143-C.json"
        if not p.is_file():self.skipTest("Actual extended G143 witness not generated")
        n=json.loads(p.read_bytes())
        # Source changes after this run can legitimately leave this evidence
        # historic; this checks the real immutable source witness itself.
        f=ROOT/n["folder"]/"m67_sluice_follow.json"
        d=json.loads(f.read_bytes())
        self.assertTrue(d["complete"])
        for w in d["waves"]:
            self.assertEqual(w["changed_after_commit"],0)
        self.assertEqual({w["wave"]:w["actual_switch"] for w in d["waves"] if w["actual_switch"]>=0},{2:345,4:382})
        self.assertEqual(n["start"],n["finish"])
        p=BASE.parent/"m67-G001-1798202958784130100"/"m67_play.json"
        if not p.is_file():self.skipTest("Actual G001 tour not available")
        r=read_native.__wrapped__(str(p),())["native"][0]
        self.assertEqual(r["check"],"tour")
        self.assertTrue(r["probe_match"])
        self.assertTrue(r["acceptance_pass"])
        self.assertIn("tests/m67_ui_tour.gd",r["probe_paths"])
    def test_real_specialized_models_remain_separate(self):
        from m67_review_receipts import specialized_for_gid,specialized_current
        rows=specialized_for_gid("G278")
        if not rows:self.skipTest("Actual G278 supplemental strategy receipts not present")
        self.assertTrue(all(r["category"]=="challenge" and r["supplement_closed"] for r in rows))
        self.assertGreaterEqual(sum(r["outcome"]=="victory" for r in rows),2)
        self.assertGreaterEqual(sum(r["outcome"]=="defeat" for r in rows),5)
        state=specialized_current("G278")
        self.assertEqual(len(rows),len(state["challenge"])+len(state["historic"]))
        self.assertFalse(state["routine"])
        self.assertTrue(all(not r["matched_current"] for r in state["historic"]))
    def test_real_boss_counterstrategy_three_source_hashes(self):
        from m67_review_receipts import specialized_for_gid,specialized_current,supplement_hashes
        folder=BASE.parent/"m67-specialized-G200-1798203166247158000"
        if not folder.is_dir():self.skipTest("Actual G200 special boss receipt not present")
        model=json.loads((folder/"model-build.json").read_bytes())
        paths=["game/tests/m67_boss_counterstrategy.gd","game/tests/m67_counterstrategy.gd","tools/run_m67_boss_counterstrategy.py"]
        rows=[r for r in specialized_for_gid("G200") if folder.name in r["proof"]]
        self.assertEqual(len(rows),3)
        for row in rows:
            self.assertEqual(row["supplement_paths"],paths)
            self.assertTrue(row["supplement_closed"])
            self.assertEqual(row["supplement_hashes"],model["supplement_start"])
        self.assertEqual(model["supplement_start"],model["supplement_finish"])
        if model["supplement_start"]!=supplement_hashes(paths):
            self.assertTrue(all(r["matched_current"] is False for r in specialized_current("G200")["historic"] if folder.name in r["proof"]))
        state=specialized_current("G200")
        self.assertEqual(len(rows),sum(folder.name in r["proof"] for k in ("challenge","historic") for r in state[k]))
        self.assertFalse(state["routine"])
        self.assertEqual(sorted(r["outcome"] for r in rows),["defeat","victory","victory"])
    def test_generic_source_order_and_no_fabricated_result(self):
        from m67_review_receipts import SPECIALIZED_SOURCES,supplement_hashes,ROOT
        from hashlib import sha256
        paths=["game/tests/m67_generic_counterstrategy.gd","game/tests/m67_counterstrategy.gd","tools/run_m67_generic_counterstrategy.py"]
        self.assertEqual(tuple(paths),SPECIALIZED_SOURCES["m67_generic_counterstrategy"])
        launcher=(ROOT/paths[-1]).read_text("utf8")
        self.assertIn('files=[qa.ROOT/"game/tests/m67_generic_counterstrategy.gd",qa.ROOT/"game/tests/m67_counterstrategy.gd",Path(__file__)]',launcher)
        self.assertEqual(supplement_hashes(paths),[sha256((ROOT/p).read_bytes()).hexdigest() for p in paths])
        self.assertEqual(supplement_hashes(paths[:-1]),[])
        self.assertEqual(supplement_hashes(list(reversed(paths))),[])
        # New strategy registration does not invent a result row.
        with patch("m67_review_receipts.BASE",ROOT/"tmp/checks"/"review-unit-no-actual-specialized-evidence"):
            from m67_review_receipts import specialized_current
            x=specialized_current("G001")
            self.assertFalse(x["challenge"])
            self.assertFalse(x["routine"])
    def test_real_order_and_reward_boundaries_stay_separate(self):
        from m67_review_boundaries import objective_receipts,order_current
        order=order_current()
        rows=order["current"]+order["historic"]
        if not rows:self.skipTest("Actual signed order fixture not present")
        r=next(r for r in rows if "1798204441992241700" in r["proof"])
        self.assertEqual(sorted(x["resolved"] for x in r["records"]),["defeat","defeat","victory"])
        failed=next(x for x in r["records"] if not x["deliver_orders"])
        self.assertEqual(failed["warehouse_hp"],8)
        self.assertTrue(failed["retry"])
        legacy=[x for x in order["historic"] if any(t in x["proof"] for t in ("1798203946552505700","1798204181957670100"))]
        self.assertEqual(len(legacy),2)
        self.assertTrue(all(not x["matched_current"] and not x["technical_pass"] and x["probe_failures"] for x in legacy))
        outpost=objective_receipts("G010")
        o=next(x for k in ("current","historic") for x in outpost[k] if "1798203747415619200" in x["proof"])["outpost"]
        self.assertEqual(o["protect_run"]["after_settle"]["settled_award"],1000)
        self.assertEqual(o["giveup_run"]["status"]["award_now"],0)
        vault=objective_receipts("G005")
        r=[x for key in ("live","historic") for x in vault[key] if x["kind"]=="reward"]
        one=next(x for x in r if x["purpose"]=="first")
        two=next(x for x in r if x["purpose"]=="replay")
        self.assertEqual((one["paid"],two["paid"]),(512,0))
        self.assertEqual(one["broken"],two["broken"])
        self.assertEqual(two["preexisting"],{"G005/vault":512})
        self.assertEqual(two["live_origin_checkpoint"],str(Path(one["proof"]).parent).replace(chr(92),"/"))
        self.assertFalse(vault["current"])
    def test_support_source_order_no_assumed_trigger(self):
        from m67_review_receipts import SPECIALIZED_SOURCES,supplement_hashes,ROOT,specialized_for_gid
        from hashlib import sha256
        paths=["game/tests/m67_support_counterstrategy.gd","game/tests/m67_generic_counterstrategy.gd","game/tests/m67_counterstrategy.gd","tools/run_m67_support_counterstrategy.py"]
        self.assertEqual(tuple(paths),SPECIALIZED_SOURCES["m67_support_counterstrategy"])
        self.assertEqual(supplement_hashes(paths[:-1]),[])
        self.assertEqual(supplement_hashes(list(reversed(paths))),[])
        if all((ROOT/p).is_file() for p in paths):
            import ast
            launcher=ast.parse((ROOT/paths[-1]).read_text("utf8"))
            spec=next(x for x in launcher.body if isinstance(x,ast.Assign) and any(isinstance(t,ast.Name) and t.id=="FILES" for t in x.targets))
            self.assertEqual(tuple(paths),ast.literal_eval(spec.value))
            self.assertEqual(supplement_hashes(paths),[sha256((ROOT/p).read_bytes()).hexdigest() for p in paths])
        else:
            self.assertEqual(supplement_hashes(paths),[])
        for gid in ("G227","G291"):
            rows=[r for r in specialized_for_gid(gid) if r["fixture"]=="m67_support_counterstrategy"]
            self.assertTrue(all(r["category"]=="challenge" and r["growth_profile"]=="C" and "support_observation" in r for r in rows))
    def test_actual_order_recovery_and_fixed_plans_are_signed(self):
        from m67_review_receipts import specialized_records,specialized_current,read_specialized,supplement_hashes
        order=BASE.parent/"m67-specialized-G035-1798206438454808200"
        if not order.is_dir():self.skipTest("No actual order counterstrategy yet")
        s=specialized_current("G035")
        runs=[r for k in ("challenge","historic") for r in s[k] if order.name in r["proof"] and r["category"]=="challenge"]
        self.assertEqual([r["outcome"] for r in runs],["victory"]*4)
        recovery=[r for k in ("resource_recovery","historic") for r in s[k] if order.name in r["proof"] and r["category"]=="resource_recovery"]
        self.assertEqual(len(recovery),2)
        self.assertTrue(all("outcome" not in r for r in recovery))
        self.assertEqual(sorted(r["recovery"]["recovery"].get("paid",0) for r in recovery),[0,6000])
        for gid,needed in (("G038",("1798206519018080900","1798206998165111300")),("G040",("1798207398115623700",))):
            rows=specialized_records(gid);selected=[r for r in rows if r.get("fixture")=="m67_fixed_counterstrategy" and any(k in r["proof"] for k in needed)]
            self.assertEqual(len(selected),len(needed)*4)
            self.assertTrue(all(r["outcome"]=="defeat" for r in selected))
            for row in selected:
                self.assertEqual(len(row["supplement_paths"]),5)
                self.assertTrue(row["supplement_closed"])
                self.assertEqual(row["supplement_hashes"][-1],row["plan_sha"])
                self.assertEqual(supplement_hashes(row["supplement_paths"][:-1]),[])
                self.assertEqual(supplement_hashes([*row["supplement_paths"][:-1],"../../G038-v1.json"]),[])
            r=selected[0];from m67_review_receipts import ROOT
            f=ROOT/r["proof"];arch=f.parent/"strategy.json";original=Path.read_bytes
            def corrupt(self):
                return original(self)+b" " if self==arch else original(self)
            with patch.object(Path,"read_bytes",corrupt):
                self.assertEqual(read_specialized.__wrapped__(str(f),()),[])
    def test_authored_order_source_scope_and_pointer_cache(self):
        from m67_review_receipts import ROOT,SPECIALIZED_SOURCES,supplement_hashes,order_pointer_names,specialized_current
        from hashlib import sha256
        paths=["game/tests/m67_authored_order_recovery.gd","game/tests/m67_generic_counterstrategy.gd","game/tests/m67_counterstrategy.gd","tools/run_m67_authored_order_recovery.py"]
        self.assertEqual(tuple(paths),SPECIALIZED_SOURCES["m67_authored_order_recovery"])
        self.assertEqual(supplement_hashes(paths),[sha256((ROOT/p).read_bytes()).hexdigest() for p in paths])
        self.assertEqual(supplement_hashes(paths[:-1]),[])
        mf=self.file.parent/"manifest.json"
        names=order_pointer_names(str(mf),mf.stat().st_mtime_ns)
        self.assertTrue(any(g=="G143" and n.startswith("authored-order-G143-C-") for g,n in names))
        self.assertTrue(any(g=="G143" and n.startswith("authored-order-replay-G143-C-") for g,n in names))
        for g in ("G106","G136"):
            for profile in ("A","C","D"):
                state=specialized_current(g,profile)
                self.assertTrue(all(x["growth_profile"]=="C" for x in state["challenge"]))
                self.assertTrue(all(x["growth_profile"] in ("A","D") for x in state["order_budget"]))
                self.assertTrue(all("outcome" not in x for x in state["resource_recovery"]))
                self.assertTrue(all(x.get("orders_fulfilled") is True for x in state["challenge"] if x.get("fixture")=="m67_authored_order_recovery" and x.get("outcome")=="victory"))
    def test_native_authored_order_projection_never_changes_defeats(self):
        from m67_review_receipts import ROOT,read_batch,batch_cache_key,specialized_current
        for g,w,l in (("G106",3,0),("G136",3,0),("G184",3,0),("G188",2,1)):
            markers=list(BASE.glob("authored-order-"+g+"-C-*.json"))
            if not markers:self.skipTest("Actual completed authored-order witness not yet produced")
            mark=json.loads(markers[0].read_bytes())
            f=ROOT/mark["original"]
            raw=f.read_bytes();old=next(r for r in json.loads(raw)["results"] if r["level"]==g and r["growth_profile"]=="C")
            self.assertEqual([r["outcome"] for r in old["runs"]],["defeat"]*3)
            out=read_batch.__wrapped__(str(f),batch_cache_key(f))[g]
            corrected=[q for q in out["qualification"] if q.get("qualification_resolution",{}).get("order_retry_resolution")]
            self.assertEqual(len(corrected),1)
            self.assertTrue(corrected[0]["technical_pass"])
            self.assertEqual(corrected[0]["original_gate_failures"],old["gate_failures"])
            self.assertEqual([r["outcome"] for r in out["model"]],["defeat"]*3)
            self.assertTrue(all(r["original_gate_failures"] for r in out["model"]))
            state=specialized_current(g);runs=[x for k in ("challenge","historic") for x in state[k] if x.get("fixture")=="m67_authored_order_recovery" and x["category"]=="challenge"]
            self.assertEqual(sum(r["outcome"]=="victory" for r in runs),w)
            self.assertEqual(sum(r["outcome"]=="defeat" for r in runs),l)
            self.assertEqual(f.read_bytes(),raw)
    def test_g182_exact_replay_joins_only_three_original_runs(self):
        from m67_review_receipts import ROOT,read_specialized,specialized_current,combine_authored_replay,read_batch,batch_cache_key
        old=BASE.parent/"m67-specialized-G182-1798208361998143900"
        new=BASE.parent/"m67-specialized-G182-1798209080550543400"
        if not old.is_dir() or not new.is_dir():self.skipTest("Actual G182 replay not yet produced")
        f=old/"m67_authored_order_recovery.json";before=f.read_bytes()
        raw=json.loads(before)
        self.assertFalse(raw["technical_pass"])
        self.assertEqual([r["outcome"] for r in raw["runs"]],["defeat","defeat","victory"])
        original=read_specialized.__wrapped__(str(f),())
        self.assertFalse(original[0]["technical_pass"])
        combined=combine_authored_replay(old,original)
        self.assertEqual([x["outcome"] for x in combined if x["category"]=="challenge"],["defeat","defeat","victory"])
        self.assertEqual(sum(r.get("technical_pass") is True for r in combined if r["category"]=="challenge"),3)
        recovery=[r for r in combined if r["category"]=="resource_recovery"]
        self.assertEqual(len(recovery),2)
        self.assertTrue(all("outcome" not in r for r in recovery))
        self.assertEqual([r["retry_witness_pass"] for r in recovery],[False,True])
        self.assertEqual(f.read_bytes(),before)
        # A corrupt live replay source signature cannot resolve the old gate.
        with patch("m67_review_receipts.order_replay_hashes",return_value=["bad"]*5):
            self.assertEqual(combine_authored_replay(old,original),original)
        tr=specialized_current("G182")
        wins=[r for r in tr["challenge"] if r.get("fixture")=="m67_authored_order_recovery" and r["outcome"]=="victory"]
        self.assertEqual(len(wins),1)
        self.assertEqual(wins[0]["hp"],10)
        self.assertTrue(wins[0]["orders_fulfilled"])
        self.assertTrue(wins[0]["authored_order_resolution"]["retry_has_no_normal_runs"])
        root=BASE/"batch-1798207937692249700"/"m67_qa_runner.json"
        ordinary=read_batch.__wrapped__(str(root),batch_cache_key(root))["G182"]["model"]
        self.assertEqual([r["outcome"] for r in ordinary],["defeat"]*3)
        original_raw=next(x for x in json.loads(root.read_bytes())["results"] if x["level"]=="G182" and x["growth_profile"]=="C")
        self.assertEqual([r.get("original_gate_failures",[]) for r in ordinary],[r["gate_failures"] for r in original_raw["runs"]])
    def test_raid_source_and_historical_nonterminal_retention(self):
        from m67_review_receipts import SPECIALIZED_SOURCES,supplement_hashes,ROOT,specialized_current
        from hashlib import sha256
        paths=["game/tests/m67_raid_counterstrategy.gd","game/tests/m67_generic_counterstrategy.gd","game/tests/m67_counterstrategy.gd","tools/run_m67_raid_counterstrategy.py"]
        self.assertEqual(tuple(paths),SPECIALIZED_SOURCES["m67_raid_counterstrategy"])
        self.assertEqual(supplement_hashes(paths),[sha256((ROOT/x).read_bytes()).hexdigest() for x in paths])
        self.assertIn('files=[qa.ROOT/"game/tests/m67_raid_counterstrategy.gd",qa.ROOT/"game/tests/m67_generic_counterstrategy.gd",qa.ROOT/"game/tests/m67_counterstrategy.gd",Path(__file__)]',(ROOT/paths[-1]).read_text("utf8"))
        r=specialized_current("G086")
        historic=[x for x in r["historic"] if "1798207846172456500" in x.get("proof","")]
        self.assertEqual(len(historic),4)
        self.assertEqual(sum(x["outcome"]=="defeat" for x in historic),3)
        nonterminal=next(x for x in historic if x["outcome"]=="battle")
        self.assertEqual(nonterminal["phase"],"battle")
        self.assertTrue(any(w["ticks"]==0 for w in nonterminal["waves"]))
        self.assertFalse(nonterminal["technical_pass"])
        self.assertTrue(nonterminal["fixture_gate_failures"])
        for g in ("G086","G104"):
            ss=specialized_current(g)
            for row in ss["challenge"]:
                if row.get("fixture")!="m67_raid_counterstrategy":continue
                self.assertEqual(row["raid_observation"]["technical_issues"],[])
                self.assertTrue(all(w["direct_queue_count"]>=15 and w["ticks"]>0 for w in row["raid_observation"]["actual_wave_progress"]))
if __name__=="__main__":unittest.main(verbosity=2)
