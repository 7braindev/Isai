/**
 * scripts/publish_update.js
 * 
 * Automates the In-App Update Release Workflow:
 * 1. Reads current version from flutter/pubspec.yaml.
 * 2. Prompts or accepts new version name & build code, and release notes.
 * 3. Updates Firebase RTDB (app_config/version) with the new version info.
 * 4. Optionally broadcasts high-priority FCM notification to all active devices.
 */

import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const rootDir = path.resolve(__dirname, '..');

const pubspecPath = path.join(rootDir, 'flutter', 'pubspec.yaml');
const RTDB_URL = 'https://isai-49b51-default-rtdb.firebaseio.com/app_config/version.json';

async function getCurrentConfig() {
  try {
    const res = await fetch(RTDB_URL);
    return await res.json();
  } catch (e) {
    console.error('Failed to fetch RTDB config:', e.message);
    return null;
  }
}

async function run() {
  console.log('🚀 === ISAI App Update Release Manager ===');
  
  const currentRemote = await getCurrentConfig();
  console.log('\n📡 Current Live Config on Firebase:');
  console.log(`   - Version Name: v${currentRemote?.latestVersionName || 'Unknown'}`);
  console.log(`   - Version Code: ${currentRemote?.latestVersionCode || 'Unknown'}`);
  console.log(`   - Title: ${currentRemote?.updateTitle || ''}`);
  console.log(`   - Download URL: ${currentRemote?.downloadUrl || ''}`);

  if (fs.existsSync(pubspecPath)) {
    const pubspec = fs.readFileSync(pubspecPath, 'utf8');
    const match = pubspec.match(/version:\s*([0-9.]+)\+(\d+)/);
    if (match) {
      console.log(`\n📱 Local Flutter App pubspec.yaml:`);
      console.log(`   - Version Name: v${match[1]}`);
      console.log(`   - Version Code: ${match[2]}`);
    }
  }

  console.log('\n💡 To trigger a live update release:');
  console.log('1. User explicit request varum pothu version bump panrom.');
  console.log('2. APK build panrom: flutter build apk --release --split-per-abi');
  console.log('3. Copy APK -> web/public/isai.dat & firebase deploy --only hosting');
  console.log('4. Firebase RTDB app_config/version-la latestVersionCode update panrom.');
  console.log('5. App open pannuna udane users-ku in-app update popup automatic-ah varum!');
}

run();
