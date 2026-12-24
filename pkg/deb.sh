set -e
arc=$1
pre=$2
dir=out/$arc
lib=$dir$pre/Library/MobileSubstrate/DynamicLibraries
rm -rf "$dir"
mkdir -p "$lib" "$dir/DEBIAN"
cp out/RaigramLite.dylib RaigramLite.plist "$lib"
chmod 755 "$lib/RaigramLite.dylib"
chmod 644 "$lib/RaigramLite.plist"
sed "s/ARC/$arc/" pkg/control > "$dir/DEBIAN/control"
dpkg-deb -Zgzip --root-owner-group -b "$dir" "out/RaigramLite_1.0_$arc.deb"
rm -rf "$dir"
