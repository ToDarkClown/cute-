"""M12 player launcher; incompatible earlier checkpoints never overwritten."""
import sys
from play_m67 import main
from m8_asset_guard import AssetGuardError,verify
from m12_asset_guard import verify as verify_m12
from m12_v2_asset_guard import verify as verify_v2
if __name__ == '__main__':
    from m20_legacy_entry import require_legacy
    require_legacy('play_m12')

if __name__=="__main__":
    if "--help" not in sys.argv[1:] and "-h" not in sys.argv[1:]:
        try:
            verify();verify_m12()
            if "--m12-art-v1" not in sys.argv[1:]:verify_v2()
        except (AssetGuardError,OSError,ValueError,KeyError) as error:
            print("历史进化资源校验未通过；未启动M12："+str(error),file=sys.stderr)
            sys.exit(2)
    main(m12=True)
