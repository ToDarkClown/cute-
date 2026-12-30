"""M8 八守卫：复用原隔离生命周期、真实选关及新档续关；不写 M6/M7 档案。"""
import sys
from play_m67 import main
from m8_asset_guard import AssetGuardError,requires_art,verify

if __name__ == '__main__':
    from m20_legacy_entry import require_legacy
    require_legacy('play_m8')

if __name__=="__main__":
    if requires_art(sys.argv[1:]):
        try:
            art=verify()
        except AssetGuardError as error:
            print("M8 启动取消：真实进化美术资源不完整。"+str(error),file=sys.stderr)
            print("请恢复本轮已审核的完整 32 形态、96 图集。仅需要明确进行旧技能或无新效果对照时，才使用 --rules legacy、--rules cards-only 或 --no-fx。",file=sys.stderr)
            sys.exit(2)
        print("M8 美术资产：32 形态 / 96 图集真实 SHA 校验通过；"+art["manifest_sha256"][:12],flush=True)
    main(m8=True)
