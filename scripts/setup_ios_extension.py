#!/usr/bin/env python3
"""Add the OsjaVPN PacketTunnel (WireGuard) and XrayTunnel (VLESS/Xray)
NetworkExtension targets to Runner.xcodeproj.

Pure standard-library script (no Ruby/gem installation needed).
Idempotent: safe to run repeatedly, e.g. from GitHub Actions before every build.

The XrayTunnel target runs the embedded Xray core inside a packet tunnel
extension so pasted vless:// links also work on iOS. It needs:
  - ios/XrayTunnel/PacketTunnelProvider.swift (checked in, from flutter_v2ray_plus)
  - ios/XrayTunnel/XRay.xcframework (downloaded by this script, pinned checksum)
  - the Tun2SocksKit Swift package (added as an SPM dependency by this script)
"""
from __future__ import annotations

import argparse
import hashlib
import io
import os
import re
import shutil
import subprocess
import urllib.request
import uuid
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PBXPROJ_PATH = os.path.join(ROOT, "ios", "Runner.xcodeproj", "project.pbxproj")

# XRay core framework used by the XrayTunnel VLESS extension (same artifact
# the flutter_v2ray_plus podspec fetches for the Runner target).
XRAY_FW_URL = (
    "https://github.com/shafiquecbl/flutter_v2ray_plus/releases/download/"
    "framework-v1.0.0/XRay.xcframework.zip"
)
XRAY_FW_SHA256 = "ab14d797a3efe5cd148054e7bd1923d95b355cee9b0a36e5a81782c6fd517d1a"
XRAY_FW_DIR = os.path.join(ROOT, "ios", "XrayTunnel", "XRay.xcframework")

# Swift package that routes the TUN device into the Xray SOCKS inbound.
TUN2SOCKS_REPO = "https://github.com/EbrahimTahernejad/Tun2SocksKit"
TUN2SOCKS_MIN_VERSION = "5.15.0"


def stable_id(seed: str) -> str:
    # Xcode expects 24 uppercase hex characters.
    return uuid.UUID(bytes=(seed.encode("utf-8") + b"\x00" * 16)[:16]).hex.upper()[:24]


class Ids:
    def __init__(self) -> None:
        self._map: dict[str, str] = {}

    def get(self, key: str) -> str:
        if key not in self._map:
            digest = hashlib.sha1(f"osjavpn:{key}".encode("utf-8")).hexdigest().upper()[:24]
            self._map[key] = digest
        return self._map[key]


IDS = Ids()


def normalize_pbxproj_bytes(raw: bytes) -> str:
    """Strip BOM/leading noise so // !$*UTF8*$! is always at byte 0."""
    if raw.startswith(b"\xef\xbb\xbf"):
        raw = raw[3:]
    elif raw.startswith((b"\xff\xfe", b"\xfe\xff")):
        raw = raw.decode("utf-16").encode("utf-8")

    marker = b"// !$*UTF8*$!"
    idx = raw.find(marker)
    if idx == -1:
        raise RuntimeError("project.pbxproj missing // !$*UTF8*$! header")
    if idx > 0:
        raw = raw[idx:]

    text = raw.decode("utf-8", errors="replace").replace("\r\n", "\n").replace("\r", "\n")
    if not text.endswith("\n"):
        text += "\n"
    return text


def insert_before_section_end(text: str, section: str, block: str) -> str:
    marker = f"/* End {section} section */"
    if marker not in text:
        raise RuntimeError(f"Missing marker {marker}")
    return text.replace(marker, block.rstrip() + "\n" + marker, 1)


def replace_block_for_id(text: str, obj_id: str, transform) -> str:
    pattern = re.compile(
        rf"(\t\t{re.escape(obj_id)}[^\n]*= \{{)(.*?)(\n\t\t\}};)", re.DOTALL
    )
    match = pattern.search(text)
    if not match:
        raise RuntimeError(f"Object {obj_id} not found")
    body = match.group(2)
    new_body = transform(body)
    return text[: match.start()] + match.group(1) + new_body + match.group(3) + text[match.end() :]


def add_to_list_field(body: str, field: str, line: str) -> str:
    pattern = re.compile(rf"({re.escape(field)} = \(\n)(.*?)(\t\t\t\);)", re.DOTALL)
    m = pattern.search(body)
    if not m:
        return body + f"\n\t\t\t{field} = (\n\t\t\t\t{line}\n\t\t\t);"
    obj_token = line.split(" ")[0]
    if re.search(rf"\b{re.escape(obj_token)}\b", m.group(2)):
        return body
    return body[: m.start(2)] + m.group(2) + "\t\t\t\t" + line + "\n" + body[m.end(2) :]


def set_build_setting(body: str, key: str, value_repr: str) -> str:
    pattern = re.compile(rf"(\t\t\t\t{re.escape(key)}(?:\[[^\]]+\])? = )([^;]*)(;)")
    if pattern.search(body):
        return pattern.sub(lambda m: f"{m.group(1)}{value_repr}{m.group(3)}", body, count=1)
    marker = "buildSettings = {\n"
    if marker not in body:
        raise RuntimeError("buildSettings block missing")
    return body.replace(marker, marker + f"\t\t\t\t{key} = {value_repr};\n", 1)


def update_entitlements(bundle_id: str) -> None:
    for rel in [
        "ios/Runner/Runner.entitlements",
        "ios/PacketTunnel/PacketTunnel.entitlements",
        "ios/XrayTunnel/XrayTunnel.entitlements",
    ]:
        path = os.path.join(ROOT, rel)
        if not os.path.exists(path):
            continue
        with open(path, "r", encoding="utf-8") as f:
            content = f.read()
        content = re.sub(r"group\.[A-Za-z0-9_.-]+", f"group.{bundle_id}", content)
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(content)


def fetch_xray_framework() -> None:
    """Download the pinned XRay.xcframework next to the XrayTunnel sources."""
    if os.path.isdir(os.path.join(XRAY_FW_DIR, "ios-arm64")):
        print("XRay.xcframework already present, skipping download.")
        return
    print("Downloading XRay.xcframework ...")
    os.makedirs(os.path.dirname(XRAY_FW_DIR), exist_ok=True)
    with urllib.request.urlopen(XRAY_FW_URL, timeout=180) as resp:
        data = resp.read()
    digest = hashlib.sha256(data).hexdigest()
    if digest != XRAY_FW_SHA256:
        raise RuntimeError(
            f"XRay.xcframework checksum mismatch: {digest} (expected {XRAY_FW_SHA256})"
        )
    with zipfile.ZipFile(io.BytesIO(data)) as zf:
        zf.extractall(os.path.dirname(XRAY_FW_DIR))
    if not os.path.isdir(os.path.join(XRAY_FW_DIR, "ios-arm64")):
        raise RuntimeError("XRay.xcframework archive layout unexpected")
    print("XRay.xcframework downloaded and verified.")


def fix_bundle_ids(text: str, bundle_id: str) -> str:
    """Apply Runner and RunnerTests bundle IDs + entitlements to the right config lists."""
    for target_name, target_bid, add_ent in [
        ("Runner", bundle_id, True),
        ("RunnerTests", f"{bundle_id}.RunnerTests", False),
    ]:
        tm = re.search(
            rf"(\w{{24}})[^\n]*= \{{\s*\n\s*isa = PBXNativeTarget;(?:(?!\n\t\t\}};).)*?name = {target_name};",
            text,
            re.DOTALL,
        )
        if not tm:
            continue
        tid = tm.group(1)
        tblock_m = re.search(rf"\t\t{tid}[^\n]*= \{{(.*?)\n\t\t\}};", text, re.DOTALL)
        if not tblock_m:
            continue
        clid_m = re.search(r"buildConfigurationList = (\w{24})", tblock_m.group(1))
        if not clid_m:
            continue
        clid = clid_m.group(1)
        clbody_m = re.search(rf"\t\t{clid}[^\n]*= \{{(.*?)\n\t\t\}};", text, re.DOTALL)
        if not clbody_m:
            continue
        cids = re.findall(r"(\w{24}) /\*", clbody_m.group(1))
        for cid in cids:
            def apply(b, bid=target_bid, ent=add_ent):
                b = set_build_setting(b, "PRODUCT_BUNDLE_IDENTIFIER", bid)
                if ent:
                    b = set_build_setting(b, "CODE_SIGN_ENTITLEMENTS", "Runner/Runner.entitlements")
                else:
                    b = re.sub(r"\n\t\t\t\tCODE_SIGN_ENTITLEMENTS = [^;]+;", "", b)
                return b

            text = replace_block_for_id(text, cid, apply)
    return text


def update_extension_bundle_ids(text: str, target_name: str, ext_bundle_id: str) -> str:
    """Rewrite PRODUCT_BUNDLE_IDENTIFIER in an existing extension target's configs."""
    ext_target_m = re.search(
        rf"(\w{{24}})[^\n]*= \{{\s*\n\s*isa = PBXNativeTarget;(?:(?!\n\t\t\}};).)*?name = {target_name};",
        text,
        re.DOTALL,
    )
    if not ext_target_m:
        return text
    ext_tid = ext_target_m.group(1)
    ext_block_m = re.search(rf"\t\t{ext_tid}[^\n]*= \{{(.*?)\n\t\t\}};", text, re.DOTALL)
    if not ext_block_m:
        return text
    ext_cl_m = re.search(r"buildConfigurationList = (\w{24})", ext_block_m.group(1))
    if not ext_cl_m:
        return text
    ext_cl_body_m = re.search(rf"\t\t{ext_cl_m.group(1)}[^\n]*= \{{(.*?)\n\t\t\}};", text, re.DOTALL)
    if not ext_cl_body_m:
        return text
    cids = re.findall(r"\t\t\t\t(\w{24}) /\*", ext_cl_body_m.group(1))
    for cid in cids:
        text = replace_block_for_id(
            text, cid, lambda b: set_build_setting(b, "PRODUCT_BUNDLE_IDENTIFIER", ext_bundle_id)
        )
    return text


def native_target_exists(text: str, name: str) -> bool:
    begin = text.find("/* Begin PBXNativeTarget section */")
    end = text.find("/* End PBXNativeTarget section */")
    if begin == -1 or end == -1:
        return False
    return f"name = {name};" in text[begin:end]


def create_xray_tunnel(
    text: str,
    xray_bundle_id: str,
    runner_target_id: str,
    root_obj_id: str,
    main_group_id: str,
    products_group_id: str,
) -> str:
    """Append every object needed for the XrayTunnel VLESS extension target."""
    build_files = []
    file_refs = []

    fr_swift = IDS.get("xray:fr:PacketTunnelProvider.swift")
    bf_swift = IDS.get("xray:bf:PacketTunnelProvider.swift")
    file_refs.append(
        f'\t\t{fr_swift} /* PacketTunnelProvider.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = PacketTunnelProvider.swift; sourceTree = "<group>"; }};'
    )
    build_files.append(
        f"\t\t{bf_swift} /* PacketTunnelProvider.swift in Sources */ = {{isa = PBXBuildFile; fileRef = {fr_swift} /* PacketTunnelProvider.swift */; }};"
    )

    extra_children = []
    for fname, ftype in [
        ("Info.plist", "text.plist.xml"),
        ("XrayTunnel.entitlements", "text.plist.entitlements"),
    ]:
        fr = IDS.get(f"xray:fr:{fname}")
        file_refs.append(
            f'\t\t{fr} /* {fname} */ = {{isa = PBXFileReference; lastKnownFileType = {ftype}; path = {fname}; sourceTree = "<group>"; }};'
        )
        extra_children.append(f"{fr} /* {fname} */")

    fr_xray = IDS.get("xray:fr:XRay.xcframework")
    bf_xray = IDS.get("xray:bf:XRay.xcframework")
    file_refs.append(
        f'\t\t{fr_xray} /* XRay.xcframework */ = {{isa = PBXFileReference; lastKnownFileType = wrapper.xcframework; path = XRay.xcframework; sourceTree = "<group>"; }};'
    )
    build_files.append(
        f"\t\t{bf_xray} /* XRay.xcframework in Frameworks */ = {{isa = PBXBuildFile; fileRef = {fr_xray} /* XRay.xcframework */; }};"
    )

    fr_resolv = IDS.get("xray:fr:libresolv.tbd")
    bf_resolv = IDS.get("xray:bf:libresolv.tbd")
    file_refs.append(
        f'\t\t{fr_resolv} /* libresolv.tbd */ = {{isa = PBXFileReference; lastKnownFileType = "sourcecode.text-based-dylib-definition"; name = libresolv.tbd; path = "usr/lib/libresolv.tbd"; sourceTree = SDKROOT; }};'
    )
    build_files.append(
        f"\t\t{bf_resolv} /* libresolv.tbd in Frameworks */ = {{isa = PBXBuildFile; fileRef = {fr_resolv} /* libresolv.tbd */; }};"
    )

    ne_marker = re.search(r"(\w{24}) /\* NetworkExtension\.framework \*/ = \{isa = PBXFileReference", text)
    if ne_marker:
        fr_ne = ne_marker.group(1)
    else:
        fr_ne = IDS.get("fr:NetworkExtension.framework")
        file_refs.append(
            f'\t\t{fr_ne} /* NetworkExtension.framework */ = {{isa = PBXFileReference; lastKnownFileType = wrapper.framework; name = NetworkExtension.framework; path = System/Library/Frameworks/NetworkExtension.framework; sourceTree = SDKROOT; }};'
        )
    bf_ne = IDS.get("xray:bf:NetworkExtension.framework")
    build_files.append(
        f"\t\t{bf_ne} /* NetworkExtension.framework in Frameworks */ = {{isa = PBXBuildFile; fileRef = {fr_ne} /* NetworkExtension.framework */; }};"
    )

    product_ref = IDS.get("xray:product:XrayTunnel.appex")
    file_refs.append(
        f'\t\t{product_ref} /* XrayTunnel.appex */ = {{isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; includeInIndex = 0; path = XrayTunnel.appex; sourceTree = BUILT_PRODUCTS_DIR; }};'
    )

    embed_bf = IDS.get("xray:bf:embed:XrayTunnel.appex")
    build_files.append(
        f"\t\t{embed_bf} /* XrayTunnel.appex in Embed App Extensions */ = {{isa = PBXBuildFile; fileRef = {product_ref} /* XrayTunnel.appex */; settings = {{ATTRIBUTES = (CodeSignOnCopy, RemoveHeadersFromCopy, ); }}; }};"
    )
    embed_phase_id = IDS.get("phase:embed")
    text = replace_block_for_id(
        text,
        embed_phase_id,
        lambda b: add_to_list_field(b, "files", f"{embed_bf} /* XrayTunnel.appex in Embed App Extensions */,"),
    )

    sources_phase_id = IDS.get("xray:phase:sources")
    frameworks_phase_id = IDS.get("xray:phase:frameworks")
    resources_phase_id = IDS.get("xray:phase:resources")
    sources_phase_block = f"""
\t\t{sources_phase_id} /* Sources */ = {{
\t\t\tisa = PBXSourcesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
\t\t\t\t{bf_swift} /* PacketTunnelProvider.swift in Sources */,
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};
"""
    frameworks_phase_block = f"""
\t\t{frameworks_phase_id} /* Frameworks */ = {{
\t\t\tisa = PBXFrameworksBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
\t\t\t\t{bf_xray} /* XRay.xcframework in Frameworks */,
\t\t\t\t{bf_resolv} /* libresolv.tbd in Frameworks */,
\t\t\t\t{bf_ne} /* NetworkExtension.framework in Frameworks */,
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};
"""
    resources_phase_block = f"""
\t\t{resources_phase_id} /* Resources */ = {{
\t\t\tisa = PBXResourcesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};
"""
    for section, block in [
        ("PBXSourcesBuildPhase", sources_phase_block),
        ("PBXFrameworksBuildPhase", frameworks_phase_block),
        ("PBXResourcesBuildPhase", resources_phase_block),
    ]:
        text = insert_before_section_end(text, section, block.strip("\n") + "\n")

    debug_xcconfig_m = re.search(r"(\w{24}) /\* Debug\.xcconfig \*/ = \{isa = PBXFileReference", text)
    release_xcconfig_m = re.search(r"(\w{24}) /\* Release\.xcconfig \*/ = \{isa = PBXFileReference", text)
    debug_xcconfig = debug_xcconfig_m.group(1) if debug_xcconfig_m else None
    release_xcconfig = release_xcconfig_m.group(1) if release_xcconfig_m else None

    configs_block_parts = []
    config_ids = {}
    for name in ["Debug", "Release", "Profile"]:
        cid = IDS.get(f"xray:cfg:ext:{name}")
        config_ids[name] = cid
        xc_ref = debug_xcconfig if name == "Debug" else release_xcconfig
        base_line = (
            f'\t\t\tbaseConfigurationReference = {xc_ref} /* {"Debug" if name == "Debug" else "Release"}.xcconfig */;\n'
            if xc_ref
            else ""
        )
        opt_level = "-Onone" if name == "Debug" else "-O"
        debug_info = "dwarf" if name == "Debug" else "dwarf-with-dsym"
        configs_block_parts.append(
            f"""\t\t{cid} /* {name} */ = {{
\t\t\tisa = XCBuildConfiguration;
{base_line}\t\t\tbuildSettings = {{
\t\t\t\tALWAYS_EMBED_SWIFT_STANDARD_LIBRARIES = NO;
\t\t\t\tCLANG_ENABLE_MODULES = YES;
\t\t\t\tCODE_SIGN_ENTITLEMENTS = XrayTunnel/XrayTunnel.entitlements;
\t\t\t\tCURRENT_PROJECT_VERSION = 1;
\t\t\t\tDEBUG_INFORMATION_FORMAT = {debug_info};
\t\t\t\tGENERATE_INFOPLIST_FILE = YES;
\t\t\t\tINFOPLIST_FILE = XrayTunnel/Info.plist;
\t\t\t\tINFOPLIST_KEY_CFBundleDisplayName = XrayTunnel;
\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 15.0;
\t\t\t\tLD_RUNPATH_SEARCH_PATHS = (
\t\t\t\t\t"$(inherited)",
\t\t\t\t\t"@executable_path/Frameworks",
\t\t\t\t\t"@executable_path/../../Frameworks",
\t\t\t\t);
\t\t\t\tMARKETING_VERSION = 1.0;
\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = {xray_bundle_id};
\t\t\t\tPRODUCT_NAME = "$(TARGET_NAME)";
\t\t\t\tSDKROOT = iphoneos;
\t\t\t\tSKIP_INSTALL = YES;
\t\t\t\tSUPPORTED_PLATFORMS = iphoneos;
\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "{opt_level}";
\t\t\t\tSWIFT_VERSION = 5.0;
\t\t\t\tTARGETED_DEVICE_FAMILY = "1,2";
\t\t\t}};
\t\t\tname = {name};
\t\t}};"""
        )

    ext_cl_id = IDS.get("xray:cl:ext")
    ext_cl_block = f"""
\t\t{ext_cl_id} /* Build configuration list for PBXNativeTarget "XrayTunnel" */ = {{
\t\t\tisa = XCConfigurationList;
\t\t\tbuildConfigurations = (
\t\t\t\t{config_ids['Debug']} /* Debug */,
\t\t\t\t{config_ids['Release']} /* Release */,
\t\t\t\t{config_ids['Profile']} /* Profile */,
\t\t\t);
\t\t\tdefaultConfigurationIsVisible = 0;
\t\t\tdefaultConfigurationName = Release;
\t\t}};
"""

    pkg_ref_id = IDS.get("xray:pkgref:Tun2SocksKit")
    pkg_dep_id = IDS.get("xray:pkgdep:Tun2SocksKit")
    spm_sections = f"""
/* Begin XCRemoteSwiftPackageReference section */
\t\t{pkg_ref_id} /* Tun2SocksKit */ = {{
\t\t\tisa = XCRemoteSwiftPackageReference;
\t\t\trepositoryURL = "{TUN2SOCKS_REPO}";
\t\t\trequirement = {{
\t\t\t\tkind = upToNextMajorVersion;
\t\t\t\tminimumVersion = {TUN2SOCKS_MIN_VERSION};
\t\t\t}};
\t\t}};
/* End XCRemoteSwiftPackageReference section */

/* Begin XCSwiftPackageProductDependency section */
\t\t{pkg_dep_id} /* Tun2SocksKit */ = {{
\t\t\tisa = XCSwiftPackageProductDependency;
\t\t\tpackage = {pkg_ref_id} /* Tun2SocksKit */;
\t\t\tproductName = Tun2SocksKit;
\t\t}};
/* End XCSwiftPackageProductDependency section */
"""
    if "/* End XCRemoteSwiftPackageReference section */" not in text:
        marker = "/* End PBXProject section */"
        if marker not in text:
            raise RuntimeError("PBXProject section end marker missing")
        text = text.replace(marker, marker + "\n" + spm_sections.strip("\n") + "\n", 1)

    ext_target_id = IDS.get("xray:target:XrayTunnel")
    ext_target_block = f"""
\t\t{ext_target_id} /* XrayTunnel */ = {{
\t\t\tisa = PBXNativeTarget;
\t\t\tbuildConfigurationList = {ext_cl_id} /* Build configuration list for PBXNativeTarget "XrayTunnel" */;
\t\t\tbuildPhases = (
\t\t\t\t{sources_phase_id} /* Sources */,
\t\t\t\t{frameworks_phase_id} /* Frameworks */,
\t\t\t\t{resources_phase_id} /* Resources */,
\t\t\t);
\t\t\tbuildRules = (
\t\t\t);
\t\t\tdependencies = (
\t\t\t);
\t\t\tname = XrayTunnel;
\t\t\tpackageProductDependencies = (
\t\t\t\t{pkg_dep_id} /* Tun2SocksKit */,
\t\t\t);
\t\t\tproductName = XrayTunnel;
\t\t\tproductReference = {product_ref} /* XrayTunnel.appex */;
\t\t\tproductType = "com.apple.product-type.app-extension";
\t\t}};
"""

    proxy_id = IDS.get("xray:proxy:XrayTunnel")
    proxy_block = f"""
\t\t{proxy_id} /* PBXContainerItemProxy */ = {{
\t\t\tisa = PBXContainerItemProxy;
\t\t\tcontainerPortal = {root_obj_id} /* Project object */;
\t\t\tproxyType = 1;
\t\t\tremoteGlobalIDString = {ext_target_id};
\t\t\tremoteInfo = XrayTunnel;
\t\t}};
"""
    dep_id = IDS.get("xray:dep:XrayTunnel")
    dep_block = f"""
\t\t{dep_id} /* PBXTargetDependency */ = {{
\t\t\tisa = PBXTargetDependency;
\t\t\ttarget = {ext_target_id} /* XrayTunnel */;
\t\t\ttargetProxy = {proxy_id} /* PBXContainerItemProxy */;
\t\t}};
"""

    xray_group_id = IDS.get("xray:grp:XrayTunnel")
    groups_block = f"""
\t\t{xray_group_id} /* XrayTunnel */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
\t\t\t\t{fr_swift} /* PacketTunnelProvider.swift */,
{chr(10).join('\t\t\t\t' + c + ',' for c in extra_children)}
\t\t\t\t{fr_xray} /* XRay.xcframework */,
\t\t\t);
\t\t\tpath = XrayTunnel;
\t\t\tsourceTree = "<group>";
\t\t}};
"""

    text = insert_before_section_end(text, "PBXBuildFile", "\n".join(build_files) + "\n")
    text = insert_before_section_end(text, "PBXFileReference", "\n".join(file_refs) + "\n")
    text = insert_before_section_end(text, "PBXGroup", groups_block.strip("\n") + "\n")
    text = insert_before_section_end(text, "XCBuildConfiguration", "\n".join(configs_block_parts) + "\n")
    text = insert_before_section_end(text, "XCConfigurationList", ext_cl_block.strip("\n") + "\n")
    text = insert_before_section_end(text, "PBXNativeTarget", ext_target_block.strip("\n") + "\n")

    if "/* Begin PBXTargetDependency section */" in text:
        text = insert_before_section_end(text, "PBXTargetDependency", dep_block.strip("\n") + "\n")
    else:
        text = text.replace(
            "/* End PBXNativeTarget section */",
            "/* End PBXNativeTarget section */\n\n/* Begin PBXTargetDependency section */\n"
            + dep_block.strip("\n")
            + "\n/* End PBXTargetDependency section */",
            1,
        )

    if "/* Begin PBXContainerItemProxy section */" in text:
        text = insert_before_section_end(text, "PBXContainerItemProxy", proxy_block.strip("\n") + "\n")
    else:
        text = text.replace(
            "/* End PBXBuildFile section */",
            "/* End PBXBuildFile section */\n\n/* Begin PBXContainerItemProxy section */\n"
            + proxy_block.strip("\n")
            + "\n/* End PBXContainerItemProxy section */",
            1,
        )

    text = replace_block_for_id(
        text, main_group_id, lambda b: add_to_list_field(b, "children", f"{xray_group_id} /* XrayTunnel */,")
    )
    text = replace_block_for_id(
        text, products_group_id, lambda b: add_to_list_field(b, "children", f"{product_ref} /* XrayTunnel.appex */,")
    )
    text = replace_block_for_id(
        text, root_obj_id, lambda b: add_to_list_field(b, "targets", f"{ext_target_id} /* XrayTunnel */,")
    )
    text = replace_block_for_id(
        text, root_obj_id, lambda b: add_to_list_field(b, "packageReferences", f"{pkg_ref_id} /* Tun2SocksKit */,")
    )
    text = replace_block_for_id(
        text,
        runner_target_id,
        lambda b: add_to_list_field(b, "dependencies", f"{dep_id} /* PBXTargetDependency */,"),
    )
    return text


def create_packet_tunnel(
    text: str,
    ext_bundle_id: str,
    bundle_id: str,
    runner_target_id: str,
    root_obj_id: str,
    main_group_id: str,
    products_group_id: str,
) -> str:
    """Create the WireGuard PacketTunnel target."""
    pt_dir = os.path.join(ROOT, "ios", "PacketTunnel")
    root_sources = sorted(["PacketTunnelProvider.swift", "WgQuickParser.swift"])
    kit_sources = sorted(
        f"WireGuardKit/{n}" for n in os.listdir(os.path.join(pt_dir, "WireGuardKit")) if n.endswith(".swift")
    )
    c_sources = sorted(
        f"WireGuardKitC/{n}" for n in os.listdir(os.path.join(pt_dir, "WireGuardKitC")) if n.endswith(".c")
    )
    all_sources = root_sources + kit_sources + c_sources

    build_files = []
    file_refs = []
    source_entries = []
    for src in all_sources:
        bf = IDS.get(f"bf:{src}")
        fr = IDS.get(f"fr:{src}")
        fname = os.path.basename(src)
        ftype = "sourcecode.swift" if src.endswith(".swift") else "sourcecode.c.c"
        build_files.append(f"\t\t{bf} /* {fname} in Sources */ = {{isa = PBXBuildFile; fileRef = {fr} /* {fname} */; }};")
        file_refs.append(
            f'\t\t{fr} /* {fname} */ = {{isa = PBXFileReference; lastKnownFileType = {ftype}; path = {fname}; sourceTree = "<group>"; }};'
        )
        source_entries.append(f"{bf} /* {fname} in Sources */")

    root_fr_ids = []
    for f in root_sources:
        fname = os.path.basename(f)
        root_fr_ids.append(f"{IDS.get(f'fr:{f}')} /* {fname} */")

    for fname, ftype in [
        ("Info.plist", "text.plist.xml"),
        ("PacketTunnel.entitlements", "text.plist.entitlements"),
        ("PacketTunnel-Bridging-Header.h", "sourcecode.c.h"),
    ]:
        fr = IDS.get(f"fr:{fname}")
        file_refs.append(
            f'\t\t{fr} /* {fname} */ = {{isa = PBXFileReference; lastKnownFileType = {ftype}; path = {fname}; sourceTree = "<group>"; }};'
        )
        root_fr_ids.append(f"{fr} /* {fname} */")

    kit_group_id = IDS.get("grp:WireGuardKit")
    kitc_group_id = IDS.get("grp:WireGuardKitC")
    packet_group_id = IDS.get("grp:PacketTunnel")

    kit_children = [f"{IDS.get(f'fr:{src}')} /* {os.path.basename(src)} */" for src in kit_sources]
    kitc_children = [f"{IDS.get(f'fr:{src}')} /* {os.path.basename(src)} */" for src in c_sources]
    for h in ["key.h", "x25519.h", "WireGuardKitC.h"]:
        fr = IDS.get(f"fr:{h}")
        file_refs.append(
            f'\t\t{fr} /* {h} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.c.h; path = {h}; sourceTree = "<group>"; }};'
        )
        kitc_children.append(f"{fr} /* {h} */")

    groups_block = f"""
\t\t{kit_group_id} /* WireGuardKit */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
{chr(10).join('\t\t\t\t' + c + ',' for c in kit_children)}
\t\t\t);
\t\t\tpath = WireGuardKit;
\t\t\tsourceTree = "<group>";
\t\t}};
\t\t{kitc_group_id} /* WireGuardKitC */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
{chr(10).join('\t\t\t\t' + c + ',' for c in kitc_children)}
\t\t\t);
\t\t\tpath = WireGuardKitC;
\t\t\tsourceTree = "<group>";
\t\t}};
\t\t{packet_group_id} /* PacketTunnel */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
{chr(10).join('\t\t\t\t' + c + ',' for c in root_fr_ids)}
\t\t\t\t{kit_group_id} /* WireGuardKit */,
\t\t\t\t{kitc_group_id} /* WireGuardKitC */,
\t\t\t);
\t\t\tpath = PacketTunnel;
\t\t\tsourceTree = "<group>";
\t\t}};
"""

    ne_fr = IDS.get("fr:NetworkExtension.framework")
    ne_bf = IDS.get("bf:NetworkExtension.framework")
    file_refs.append(
        f'\t\t{ne_fr} /* NetworkExtension.framework */ = {{isa = PBXFileReference; lastKnownFileType = wrapper.framework; name = NetworkExtension.framework; path = System/Library/Frameworks/NetworkExtension.framework; sourceTree = SDKROOT; }};'
    )
    build_files.append(
        f"\t\t{ne_bf} /* NetworkExtension.framework in Frameworks */ = {{isa = PBXBuildFile; fileRef = {ne_fr} /* NetworkExtension.framework */; }};"
    )

    product_ref = IDS.get("product:PacketTunnel.appex")
    file_refs.append(
        f'\t\t{product_ref} /* PacketTunnel.appex */ = {{isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; includeInIndex = 0; path = PacketTunnel.appex; sourceTree = BUILT_PRODUCTS_DIR; }};'
    )

    embed_bf = IDS.get("bf:embed:PacketTunnel.appex")
    build_files.append(
        f"\t\t{embed_bf} /* PacketTunnel.appex in Embed App Extensions */ = {{isa = PBXBuildFile; fileRef = {product_ref} /* PacketTunnel.appex */; settings = {{ATTRIBUTES = (CodeSignOnCopy, RemoveHeadersFromCopy, ); }}; }};"
    )
    embed_phase_id = IDS.get("phase:embed")
    embed_phase_block = f"""
\t\t{embed_phase_id} /* Embed App Extensions */ = {{
\t\t\tisa = PBXCopyFilesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tdstPath = "";
\t\t\tdstSubfolderSpec = 13;
\t\t\tfiles = (
\t\t\t\t{embed_bf} /* PacketTunnel.appex in Embed App Extensions */,
\t\t\t);
\t\t\tname = "Embed App Extensions";
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};
"""

    sources_phase_id = IDS.get("phase:sources")
    frameworks_phase_id = IDS.get("phase:frameworks")
    resources_phase_id = IDS.get("phase:resources")
    script_phase_id = IDS.get("phase:gobridge")

    sources_phase_block = f"""
\t\t{sources_phase_id} /* Sources */ = {{
\t\t\tisa = PBXSourcesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
{chr(10).join('\t\t\t\t' + s + ',' for s in source_entries)}
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};
"""
    frameworks_phase_block = f"""
\t\t{frameworks_phase_id} /* Frameworks */ = {{
\t\t\tisa = PBXFrameworksBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
\t\t\t\t{ne_bf} /* NetworkExtension.framework in Frameworks */,
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};
"""
    resources_phase_block = f"""
\t\t{resources_phase_id} /* Resources */ = {{
\t\t\tisa = PBXResourcesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};
"""
    make_script = (
        'export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"\n'
        "export GOFLAGS=-buildvcs=false\n"
        'make -C "$SRCROOT/PacketTunnel/WireGuardKitGo" '
        'CONFIGURATION_BUILD_DIR="$BUILT_PRODUCTS_DIR/wggo" '
        'CONFIGURATION_TEMP_DIR="$DERIVED_FILE_DIR/wggo-tmp" version-header build\n'
    )
    escaped_script = make_script.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
    script_phase_block = f"""
\t\t{script_phase_id} /* Build WireGuard Go Bridge */ = {{
\t\t\tisa = PBXShellScriptBuildPhase;
\t\t\talwaysOutOfDate = 1;
\t\t\tbasedOnDependencyAnalysis = 0;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
\t\t\t);
\t\t\tinputPaths = (
\t\t\t);
\t\t\tname = "Build WireGuard Go Bridge";
\t\t\toutputPaths = (
\t\t\t\t"$(BUILT_PRODUCTS_DIR)/wggo/libwg-go.a",
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t\tshellPath = /bin/sh;
\t\t\tshellScript = "{escaped_script}";
\t\t}};
"""

    debug_xcconfig_m = re.search(r"(\w{24}) /\* Debug\.xcconfig \*/ = \{isa = PBXFileReference", text)
    release_xcconfig_m = re.search(r"(\w{24}) /\* Release\.xcconfig \*/ = \{isa = PBXFileReference", text)
    debug_xcconfig = debug_xcconfig_m.group(1) if debug_xcconfig_m else None
    release_xcconfig = release_xcconfig_m.group(1) if release_xcconfig_m else None

    configs_block_parts = []
    config_ids = {}
    for name in ["Debug", "Release", "Profile"]:
        cid = IDS.get(f"cfg:ext:{name}")
        config_ids[name] = cid
        xc_ref = debug_xcconfig if name == "Debug" else release_xcconfig
        base_line = (
            f'\t\t\tbaseConfigurationReference = {xc_ref} /* {"Debug" if name == "Debug" else "Release"}.xcconfig */;\n'
            if xc_ref
            else ""
        )
        opt_level = "-Onone" if name == "Debug" else "-O"
        debug_info = "dwarf" if name == "Debug" else "dwarf-with-dsym"
        configs_block_parts.append(
            f"""\t\t{cid} /* {name} */ = {{
\t\t\tisa = XCBuildConfiguration;
{base_line}\t\t\tbuildSettings = {{
\t\t\t\tALWAYS_EMBED_SWIFT_STANDARD_LIBRARIES = NO;
\t\t\t\tCLANG_ENABLE_MODULES = YES;
\t\t\t\tCODE_SIGN_ENTITLEMENTS = PacketTunnel/PacketTunnel.entitlements;
\t\t\t\tCURRENT_PROJECT_VERSION = 1;
\t\t\t\tDEBUG_INFORMATION_FORMAT = {debug_info};
\t\t\t\tENABLE_USER_SCRIPT_SANDBOXING = NO;
\t\t\t\tHEADER_SEARCH_PATHS = (
\t\t\t\t\t"$(inherited)",
\t\t\t\t\t"$(SRCROOT)/PacketTunnel/WireGuardKitC",
\t\t\t\t\t"$(SRCROOT)/PacketTunnel/WireGuardKitGo",
\t\t\t\t);
\t\t\t\tINFOPLIST_FILE = PacketTunnel/Info.plist;
\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 15.0;
\t\t\t\tLD_RUNPATH_SEARCH_PATHS = (
\t\t\t\t\t"$(inherited)",
\t\t\t\t\t"@executable_path/Frameworks",
\t\t\t\t\t"@executable_path/../../Frameworks",
\t\t\t\t);
\t\t\t\tLIBRARY_SEARCH_PATHS = (
\t\t\t\t\t"$(inherited)",
\t\t\t\t\t"$(BUILT_PRODUCTS_DIR)/wggo",
\t\t\t\t);
\t\t\t\tMARKETING_VERSION = 1.0.0;
\t\t\t\tOTHER_LDFLAGS = (
\t\t\t\t\t"$(inherited)",
\t\t\t\t\t"-lwg-go",
\t\t\t\t);
\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = {ext_bundle_id};
\t\t\t\tPRODUCT_NAME = "$(TARGET_NAME)";
\t\t\t\tSDKROOT = iphoneos;
\t\t\t\tSKIP_INSTALL = YES;
\t\t\t\tSUPPORTED_PLATFORMS = iphoneos;
\t\t\t\tSWIFT_OBJC_BRIDGING_HEADER = "PacketTunnel/PacketTunnel-Bridging-Header.h";
\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "{opt_level}";
\t\t\t\tSWIFT_PRECOMPILE_BRIDGING_HEADER = NO;
\t\t\t\tSWIFT_VERSION = 5.0;
\t\t\t\tTARGETED_DEVICE_FAMILY = "1,2";
\t\t\t}};
\t\t\tname = {name};
\t\t}};"""
        )

    ext_cl_id = IDS.get("cl:ext")
    ext_cl_block = f"""
\t\t{ext_cl_id} /* Build configuration list for PBXNativeTarget "PacketTunnel" */ = {{
\t\t\tisa = XCConfigurationList;
\t\t\tbuildConfigurations = (
\t\t\t\t{config_ids['Debug']} /* Debug */,
\t\t\t\t{config_ids['Release']} /* Release */,
\t\t\t\t{config_ids['Profile']} /* Profile */,
\t\t\t);
\t\t\tdefaultConfigurationIsVisible = 0;
\t\t\tdefaultConfigurationName = Release;
\t\t}};
"""
    ext_target_id = IDS.get("target:PacketTunnel")
    ext_target_block = f"""
\t\t{ext_target_id} /* PacketTunnel */ = {{
\t\t\tisa = PBXNativeTarget;
\t\t\tbuildConfigurationList = {ext_cl_id} /* Build configuration list for PBXNativeTarget "PacketTunnel" */;
\t\t\tbuildPhases = (
\t\t\t\t{script_phase_id} /* Build WireGuard Go Bridge */,
\t\t\t\t{sources_phase_id} /* Sources */,
\t\t\t\t{frameworks_phase_id} /* Frameworks */,
\t\t\t\t{resources_phase_id} /* Resources */,
\t\t\t);
\t\t\tbuildRules = (
\t\t\t);
\t\t\tdependencies = (
\t\t\t);
\t\t\tname = PacketTunnel;
\t\t\tproductName = PacketTunnel;
\t\t\tproductReference = {product_ref} /* PacketTunnel.appex */;
\t\t\tproductType = "com.apple.product-type.app-extension";
\t\t}};
"""

    proxy_id = IDS.get("proxy:PacketTunnel")
    proxy_block = f"""
\t\t{proxy_id} /* PBXContainerItemProxy */ = {{
\t\t\tisa = PBXContainerItemProxy;
\t\t\tcontainerPortal = {root_obj_id} /* Project object */;
\t\t\tproxyType = 1;
\t\t\tremoteGlobalIDString = {ext_target_id};
\t\t\tremoteInfo = PacketTunnel;
\t\t}};
"""

    dep_id = IDS.get("dep:PacketTunnel")
    dep_block = f"""
\t\t{dep_id} /* PBXTargetDependency */ = {{
\t\t\tisa = PBXTargetDependency;
\t\t\ttarget = {ext_target_id} /* PacketTunnel */;
\t\t\ttargetProxy = {proxy_id} /* PBXContainerItemProxy */;
\t\t}};
"""

    text = insert_before_section_end(text, "PBXBuildFile", "\n".join(build_files) + "\n")
    text = insert_before_section_end(text, "PBXFileReference", "\n".join(file_refs) + "\n")
    text = insert_before_section_end(text, "PBXGroup", groups_block.strip("\n") + "\n")
    text = insert_before_section_end(text, "PBXCopyFilesBuildPhase", embed_phase_block.strip("\n") + "\n")
    text = insert_before_section_end(text, "PBXSourcesBuildPhase", sources_phase_block.strip("\n") + "\n")
    text = insert_before_section_end(text, "PBXFrameworksBuildPhase", frameworks_phase_block.strip("\n") + "\n")
    text = insert_before_section_end(text, "PBXResourcesBuildPhase", resources_phase_block.strip("\n") + "\n")
    text = insert_before_section_end(text, "PBXShellScriptBuildPhase", script_phase_block.strip("\n") + "\n")
    text = insert_before_section_end(text, "XCBuildConfiguration", "\n".join(configs_block_parts) + "\n")
    text = insert_before_section_end(text, "XCConfigurationList", ext_cl_block.strip("\n") + "\n")
    text = insert_before_section_end(text, "PBXNativeTarget", ext_target_block.strip("\n") + "\n")

    if "/* Begin PBXTargetDependency section */" in text:
        text = insert_before_section_end(text, "PBXTargetDependency", dep_block.strip("\n") + "\n")
    else:
        text = text.replace(
            "/* End PBXNativeTarget section */",
            "/* End PBXNativeTarget section */\n\n/* Begin PBXTargetDependency section */\n"
            + dep_block.strip("\n")
            + "\n/* End PBXTargetDependency section */",
            1,
        )

    if "/* Begin PBXContainerItemProxy section */" in text:
        text = insert_before_section_end(text, "PBXContainerItemProxy", proxy_block.strip("\n") + "\n")
    else:
        text = text.replace(
            "/* End PBXBuildFile section */",
            "/* End PBXBuildFile section */\n\n/* Begin PBXContainerItemProxy section */\n"
            + proxy_block.strip("\n")
            + "\n/* End PBXContainerItemProxy section */",
            1,
        )

    text = replace_block_for_id(
        text, main_group_id, lambda b: add_to_list_field(b, "children", f"{packet_group_id} /* PacketTunnel */,")
    )
    text = replace_block_for_id(
        text, products_group_id, lambda b: add_to_list_field(b, "children", f"{product_ref} /* PacketTunnel.appex */,")
    )
    text = replace_block_for_id(
        text, root_obj_id, lambda b: add_to_list_field(b, "targets", f"{ext_target_id} /* PacketTunnel */,")
    )
    text = replace_block_for_id(
        text,
        runner_target_id,
        lambda b: add_to_list_field(
            add_to_list_field(b, "dependencies", f"{dep_id} /* PBXTargetDependency */,"),
            "buildPhases",
            f"{embed_phase_id} /* Embed App Extensions */,",
        ),
    )

    print(f"Added PacketTunnel target ({ext_bundle_id}) to Runner.xcodeproj successfully.")
    return text


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle-id", default=os.environ.get("IOS_BUNDLE_ID", "com.osjavpn.app"))
    parser.add_argument(
        "--skip-framework-fetch",
        action="store_true",
        help="Do not download XRay.xcframework (e.g. offline runs).",
    )
    args = parser.parse_args()
    bundle_id = args.bundle_id.strip()
    ext_bundle_id = f"{bundle_id}.PacketTunnel"
    xray_bundle_id = f"{bundle_id}.XrayTunnel"

    update_entitlements(bundle_id)
    if not args.skip_framework_fetch:
        fetch_xray_framework()

    with open(PBXPROJ_PATH, "rb") as f:
        raw_pbx = f.read()
    text = normalize_pbxproj_bytes(raw_pbx)

    runner_target_id_m = re.search(
        r"(\w{24}) /\* Runner \*/ = \{\s*\n\s*isa = PBXNativeTarget;", text
    )
    if not runner_target_id_m:
        raise RuntimeError("Runner native target not found")
    runner_target_id = runner_target_id_m.group(1)
    main_group_id = re.search(r"mainGroup = (\w{24})", text).group(1)
    products_group_id = re.search(r"productRefGroup = (\w{24})", text).group(1)
    root_obj_id = re.search(r"rootObject = (\w{24})", text).group(1)

    text = fix_bundle_ids(text, bundle_id)

    if native_target_exists(text, "PacketTunnel"):
        text = update_extension_bundle_ids(text, "PacketTunnel", ext_bundle_id)
        print(f"PacketTunnel target already present, updated to {ext_bundle_id}")
    else:
        text = create_packet_tunnel(
            text, ext_bundle_id, bundle_id, runner_target_id, root_obj_id, main_group_id, products_group_id
        )

    if native_target_exists(text, "XrayTunnel"):
        text = update_extension_bundle_ids(text, "XrayTunnel", xray_bundle_id)
        print(f"XrayTunnel target already present, updated to {xray_bundle_id}")
    else:
        text = create_xray_tunnel(
            text, xray_bundle_id, runner_target_id, root_obj_id, main_group_id, products_group_id
        )
        print(f"Added XrayTunnel target ({xray_bundle_id}) to Runner.xcodeproj successfully.")

    if text.count("{") != text.count("}"):
        raise RuntimeError("Unbalanced braces after patching pbxproj")
    ids_list = re.findall(r"\n\t\t(\w{24})[^\n]*= \{", text)
    if len(ids_list) != len(set(ids_list)):
        raise RuntimeError("Duplicate PBX object IDs found")

    backup_path = PBXPROJ_PATH + ".bak"
    shutil.copy2(PBXPROJ_PATH, backup_path)
    try:
        with open(PBXPROJ_PATH, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        if shutil.which("plutil"):
            proc = subprocess.run(
                ["plutil", "-lint", PBXPROJ_PATH],
                capture_output=True,
                text=True,
            )
            if proc.returncode != 0:
                print(
                    f"::warning::plutil lint warning: {proc.stdout.strip()} {proc.stderr.strip()}"
                )
        if shutil.which("xcodebuild"):
            xc = subprocess.run(
                ["xcodebuild", "-list", "-project", os.path.dirname(PBXPROJ_PATH)],
                capture_output=True,
                text=True,
            )
            if xc.returncode != 0:
                print(
                    f"::warning::xcodebuild -list output:\n{xc.stdout}\n{xc.stderr}"
                )
    except Exception:
        shutil.move(backup_path, PBXPROJ_PATH)
        raise
    else:
        if os.path.exists(backup_path):
            os.remove(backup_path)


if __name__ == "__main__":
    main()
