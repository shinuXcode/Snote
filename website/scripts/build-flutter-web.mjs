import { spawnSync } from "node:child_process";
import { cpSync, existsSync, mkdirSync, rmSync } from "node:fs";
import { dirname, join, resolve, sep } from "node:path";
import { tmpdir } from "node:os";
import { fileURLToPath } from "node:url";

const scriptDir = dirname(fileURLToPath(import.meta.url));
const repoRoot = resolve(scriptDir, "../..");
const appDir = join(repoRoot, "app");
const outputDir = join(appDir, "build", "web");
const publicDir = join(repoRoot, "website", "public", "snotee-web");
const flutterVersion = process.env.SNOTEE_FLUTTER_VERSION || "3.47.3";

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
run(dart, ["run", "sqflite_common_ffi_web:setup"], appDir);
run(dart, ["run", "pdfx:install_web"], appDir);
run(flutter, ["build", "web", "--release", "--base-href", "/snotee-web/"], appDir);

if (!existsSync(join(outputDir, "index.html"))) {
  throw new Error("Flutter web build completed without build/web/index.html.");
}
rmSync(publicDir, { recursive: true, force: true });
mkdirSync(dirname(publicDir), { recursive: true });
cpSync(outputDir, publicDir, { recursive: true });
console.log(`Snotee Web workspace copied to ${publicDir}`);
