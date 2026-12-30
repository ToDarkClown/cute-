"""M11 player launcher. A distinct checkpoint namespace, no production saves."""
import sys
from play_m67 import main
from m8_asset_guard import AssetGuardError,verify
if __name__ == '__main__':
    from m20_legacy_entry import require_legacy
    require_legacy('play_m11')

if __name__=="__main__":
    if "--help" not in sys.argv[1:] and "-h" not in sys.argv[1:]:
        try:verify()
        except AssetGuardError as error:
            print("进化角色资源校验未通过；未启动M11："+str(error),file=sys.stderr)
            sys.exit(2)
    main(m11=True)
