"""S7 amendments on top of the *unchanged* guardian-refresh byte receipts.

Historical blobs 8dbebf7e:game/data/content.json and 8284caeb:game/data/
{s5_rules,s5_balance_v2}.json give the original hashes with Windows CRLF.
ce73a2ba inserted only the S7-3C single_block_rules stanza; 2504c36e
renamed the chicken (presentation policy 1a7ad207). Never derive approvals
from the working tree. The accepted postimages are pinned, as is the inverse
patch that must reconstruct the corresponding historical SHA-256.
"""
from hashlib import sha256

# path -> (exact occurrences of the new name, SHA-256 of the reviewed LF blob)
AMENDMENTS = {
    "game/data/content.json": (4, "114b566db40a38c2e2563dbc32b419d06196e9c5cda7afa0726fc68b27c04f43"),
    "game/data/s5_rules.json": (6, "6f28ce4e7ad31e883f622c45eaf7924d5ca24314c7f20ad97fc6a0fae21b6197"),
    "game/data/s5_balance_v2.json": (1, "3278ac662e114fe94a59f93cbe75e0bc30e21bef10eff2ed4085698321f83689"),
}
OLD = "篮球鸡".encode("utf-8")
NEW = "鸡太美".encode("utf-8")


def matches_receipt(path: str, raw: bytes, frozen_sha256: str) -> bool:
    """Only three amendments, in homogeneous LF (git) or CRLF (Windows)."""
    if path not in AMENDMENTS:
        return sha256(raw).hexdigest() == frozen_sha256
    count, target = AMENDMENTS[path]
    lf = raw.replace(b"\r\n", b"\n")
    if raw != lf and raw != lf.replace(b"\n", b"\r\n"):
        return False
    if sha256(lf).hexdigest() != target or lf.count(NEW) != count:
        return False
    original = lf.replace(NEW, OLD).replace(b"\n", b"\r\n")
    if path == "game/data/s5_balance_v2.json":
        # Never ignore an arbitrary rules object: require this exact insertion.
        start = original.index(b'  "single_block_rules": {')
        end = original.index(b'  "date":', start)
        if sha256(original[start:end]).hexdigest() != "0a9e2ec82e271c026c628cdf11820df3568a179b54f270849dfcefd1a814717c":
            return False
        original = original[:start] + original[end:]
    return sha256(original).hexdigest() == frozen_sha256
