SDK := $(shell xcrun --sdk iphoneos --show-sdk-path)
SRC := $(wildcard src/*.m) src/tl.c
LIB := out/RaigramLite.dylib
FLG := -isysroot $(SDK) -dynamiclib -fobjc-arc -Os -Wall -Werror -Wno-deprecated-declarations -install_name /Library/MobileSubstrate/DynamicLibraries/RaigramLite.dylib
FWK := -framework UIKit -framework Foundation -framework QuartzCore -framework AVKit -framework AVFoundation -framework CoreMedia -framework AudioToolbox -lsqlite3

all: $(LIB) deb

$(LIB): $(SRC) $(wildcard src/*.h)
	mkdir -p out
	xcrun clang $(FLG) -target arm64-apple-ios14.0 $(FWK) $(SRC) -o out/arm64.dylib
	xcrun clang $(FLG) -target arm64e-apple-ios14.0 $(FWK) $(SRC) -o out/arm64e.dylib
	lipo -create out/arm64.dylib out/arm64e.dylib -output $@
	rm out/arm64.dylib out/arm64e.dylib
	strip -x $@
	ldid -S $@

deb: $(LIB)
	sh pkg/deb.sh iphoneos-arm ""
	sh pkg/deb.sh iphoneos-arm64 /var/jb
	sh pkg/deb.sh iphoneos-arm64e ""

clean:
	rm -rf out

.PHONY: all deb clean
