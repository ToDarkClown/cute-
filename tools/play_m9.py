"""Player launcher for M9; never writes to M8/M67 progress."""
import sys
from play_m67 import main
from m8_asset_guard import AssetGuardError,verify
if __name__ == '__main__':
    from m20_legacy_entry import require_legacy
    require_legacy('play_m9')

if __name__=="__main__":
    if "--help" not in sys.argv[1:] and "-h" not in sys.argv[1:]:
        try: verify()
        except AssetGuardError as error:
            print("进化角色资源校验未通过；未启动M9："+str(error),file=sys.stderr)
            sys.exit(2)
    main(m9=True)
