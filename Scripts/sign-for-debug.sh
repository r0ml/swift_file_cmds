#!/bin/zsh
# Ad-hoc sign every command built by this package with get-task-allow so the
# debugger can attach to it (Xcode only adds this entitlement to app targets).
# Usage: sign-for-debug.sh [products-dir]   (defaults to $BUILT_PRODUCTS_DIR)

here=${0:A:h}
products=${1:-$BUILT_PRODUCTS_DIR}
[[ -d $products ]] || { echo "sign-for-debug: no products dir '$products'" >&2; exit 1 }

for dir in $here/../Sources/*(/N); do
  bin=$products/${dir:t}
  [[ -f $bin && -x $bin ]] || continue
  file -b $bin | grep -q 'Mach-O.*executable' || continue
  # skip if already carrying the entitlement
  codesign -d --entitlements - $bin 2>&1 | grep -q get-task-allow && continue
  codesign -f -s - --entitlements $here/debug.entitlements $bin && echo "signed ${bin:t}"
done
