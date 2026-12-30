"""Explicit isolated teaching-only G001–G004 entry, does not include shop/mode tests."""
import os
import m15_player_qa as formal
if __name__=='__main__':
    os.environ['GG_M16R_COURSE_ONLY']='1'
    raise SystemExit(formal.run('course'))
