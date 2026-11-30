
const fs = require("node:fs");
const path = require("node:path");
const { execFileSync } = require("node:child_process");

const root = path.resolve(__dirname, "..");

const sourceSweeper = path.join(root, "workers", "sweeper", "index.js");
const sourceShared = path.join(root, "workers", "shared", "jobs.js");

const manifestDir = path.join(__dirname, "sweeper-package");
const outputDir = path.join(root, "lambda-packages", "sweeper");

// Remove the previous generated package
fs.rmSync(outputDir, { recursive: true, force: true });

// Create package structure
fs.mkdirSync(path.join(outputDir, "sweeper"), { recursive: true });
fs.mkdirSync(path.join(outputDir, "shared"), { recursive: true });

// Copy Prem's latest source code
fs.copyFileSync(
  sourceSweeper,
  path.join(outputDir, "sweeper", "index.js")
);

fs.copyFileSync(
  sourceShared,
  path.join(outputDir, "shared", "jobs.js")
);

// Copy tracked dependency manifests
for (const filename of ["package.json", "package-lock.json"]) {
  fs.copyFileSync(
    path.join(manifestDir, filename),
    path.join(outputDir, filename)
  );
}

// Install production dependencies
const npm = process.platform === "win32" ? "npm.cmd" : "npm";

execFileSync(npm, ["ci", "--omit=dev"], {
  cwd: outputDir,
  stdio: "inherit",
  shell: process.platform === "win32"
});

console.log("Sweeper Lambda package built successfully.");
