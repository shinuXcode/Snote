import { spawnSync } from "node:child_process";
import { cpSync, existsSync, mkdirSync, rmSync, statSync } from "node:fs";
import { dirname, join, resolve, sep } from "node:path";
import { tmpdir } from "node:os";
import { fileURLToPath } from "node:url";

const scriptDir = dirname(fileURLToPath(import.meta.url));
const repoRoot = resolve(scriptDir, "../..");
const appDir = join(repoRoot, "app");
const outputDir = join(appDir, "build", "web");
const webSourceDir = join(appDir, "web");
const publicDir = join(repoRoot, "website", "public", "snotee-web");
const flutterVersion = process.env.SNOTEE_FLUTTER_VERSION || "3.47.3";
const requiredWebRuntimeFiles = ["index.html", "sqlite3.wasm", "sqflite_sw.js"];

if (!existsSync(join(appDir, "pubspec.yaml"))) {
  throw new Error("The Vercel project must include files outside the website root directory so this build can access ../app.");
}

function run(command, args, cwd, env = process.env) {
  const result = spawnSync(command, args, {
    cwd,
    env,
    stdio: "inherit",
    shell: process.platform === "win32",
  });
  if (result.error) throw result.error;
  if (result.status !== 0) {
    throw new Error(`Command failed (${result.status}): ${command} ${args.join(" ")}`);
  }
}

function available(command) {
  const result = spawnSync(command, ["--version"], {
    stdio: "ignore",
    shell: process.platform === "win32",
  });
  return result.status === 0;
}

function assertRuntimeFiles(directory, stage) {
  const missing = requiredWebRuntimeFiles.filter((file) => {
    const path = join(directory, file);
    return !existsSync(path) || statSync(path).size === 0;
  });
  if (missing.length) {
    throw new Error(
      `Snotee Web ${stage} is incomplete. Missing or empty runtime files: ${missing.join(", ")}. ` +
      "SQLite Web requires sqlite3.wasm and sqflite_sw.js beside index.html.",
    );
  }
}

let flutter = process.env.FLUTTER_BIN || "flutter";
if (!available(flutter)) {
  const sdkDir = join(tmpdir(), `snotee-flutter-${flutterVersion}`);
  if (!existsSync(join(sdkDir, "bin", process.platform === "win32" ? "flutter.bat" : "flutter"))) {
    mkdirSync(dirname(sdkDir), { recursive: true });
    run("git", [
      "clone", "--depth", "1", "--filter=blob:none",
      "--branch", flutterVersion,
      "https://github.com/flutter/flutter.git", sdkDir,
    ], repoRoot);
  }
  flutter = join(sdkDir, "bin", process.platform === "win32" ? "flutter.bat" : "flutter");
}

let dart = process.env.DART_BIN || "dart";
if (flutter.includes(sep)) {
  const candidate = join(dirname(resolve(flutter)), process.platform === "win32" ? "dart.bat" : "dart");
  if (existsSync(candidate)) dart = candidate;
}

run(flutter, ["config", "--no-analytics"], appDir);
run(flutter, ["create", "--platforms=web", "--org=com.snote", "--no-pub", "."], appDir);
run(flutter, ["pub", "get"], appDir);
// Force regeneration so the shared worker always matches the resolved SQLite
// packages, including when sqflite_common_ffi changes without a web-package bump.
run(dart, ["run", "sqflite_common_ffi_web:setup", "--force"], appDir);
run(dart, ["run", "pdfx:install_web"], appDir);
assertRuntimeFiles(webSourceDir, "source setup");
run(flutter, ["build", "web", "--release", "--base-href", "/snotee-web/"], appDir);

assertRuntimeFiles(outputDir, "release build");
rmSync(publicDir, { recursive: true, force: true });
mkdirSync(dirname(publicDir), { recursive: true });
cpSync(outputDir, publicDir, { recursive: true });
assertRuntimeFiles(publicDir, "website deployment copy");
console.log(`Snotee Web workspace copied to ${publicDir}`);
