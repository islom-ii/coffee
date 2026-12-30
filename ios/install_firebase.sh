#!/bin/sh
set -eu
dest="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH/GoogleService-Info.plist"
case "$FLUTTER_TARGET" in
  *main_prod.dart|*main_dev.dart)
    : "${FOODPOINT_FIREBASE_PLIST:?Specify the iOS Firebase plist for this environment}"
    bundle=$(/usr/libexec/PlistBuddy -c 'Print :BUNDLE_ID' "$FOODPOINT_FIREBASE_PLIST")
    if [ "$bundle" != "$PRODUCT_BUNDLE_IDENTIFIER" ]; then
      echo "error: Firebase bundle ID mismatch"
      exit 1
    fi
    /usr/bin/install -m 644 "$FOODPOINT_FIREBASE_PLIST" "$dest"
    ;;
  *)
    if [ -f "$dest" ]; then /bin/unlink "$dest"; fi
    ;;
esac
