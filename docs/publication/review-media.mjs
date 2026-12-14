// Review only: never edits image bytes or copies the restricted Pinterest asset.
import fs from 'node:fs/promises';
import path from 'node:path';
import crypto from 'node:crypto';
const root=process.cwd(),sdkTemplates='C:/dev/flutter/packages/flutter_tools/templates';
const image=/\.(png|jpe?g|webp|ico|svg|gif|mp4|mp3|ttf|woff2?)$/i;
async function walk(dir){const result=[];for(const e of await fs.readdir(dir,{withFileTypes:true})){if(['ephemeral','build','.gradle','.symlinks','Pods'].includes(e.name))continue;const p=path.join(dir,e.name);if(e.isDirectory())result.push(...await walk(p));else if(image.test(e.name))result.push(p);}return result;}
const digest=b=>crypto.createHash('sha256').update(b).digest('hex');
const templateHashes=new Map();
for(const p of await walk(sdkTemplates)){const h=digest(await fs.readFile(p));if(!templateHashes.has(h))templateHashes.set(h,path.relative(sdkTemplates,p).replaceAll('\\','/'));}
const files=[];for(const dir of ['assets','android/app/src/main/res','ios/Runner/Assets.xcassets','macos/Runner/Assets.xcassets','windows/runner/resources','web']){try{files.push(...await walk(path.join(root,dir)));}catch(e){if(e.code!=='ENOENT')throw e;}}
const result=[];
for(const p of files){
 const bytes=await fs.readFile(p),file=path.relative(root,p).replaceAll('\\','/'),hash=digest(bytes),template=templateHashes.get(hash);
 const metadata=[];
 if(bytes.subarray(1,4).toString()==='PNG'){
  for(let o=8;o+12<=bytes.length;){const len=bytes.readUInt32BE(o),type=bytes.subarray(o+4,o+8).toString();if(['tEXt','iTXt','zTXt','eXIf'].includes(type))metadata.push(type);o+=len+12;}
 }else if(bytes[0]===255&&bytes[1]===216){
  for(let o=2;o+4<=bytes.length;){if(bytes[o]!==255)break;const marker=bytes[o+1];if(marker===0xDA||marker===0xD9)break;const len=bytes.readUInt16BE(o+2);if(len<2)break;if(marker===0xE1)metadata.push('APP1/EXIF-or-XMP');if(marker===0xEB)metadata.push('APP11/JUMBF');o+=len+2;}
 }
 let origin,status;
 if(file==='assets/images/login_banner.png'){origin='Original geometric composition generated from docs/publication/generate-original-banner.ps1; no source images';status='Original provisional resource authorized for this release; see login_banner.provenance.json';}
 else if(file.startsWith('assets/images/rewards/')){origin='AI generated according to rewards/provenance.json';status='Documented AI provenance; no claim of exclusivity or general project license';}
 else if(template){origin='Byte-identical Flutter SDK template';status='Include with Flutter third-party copyright/conditions notice';}
 else if(/^(ios\/Runner\/Assets\.xcassets\/AppIcon|macos\/Runner\/Assets\.xcassets\/AppIcon|windows\/runner\/resources\/app_icon|web\/(icons\/|favicon))/.test(file)){
  origin='Flutter scaffold icon family, visually identified; exact template version not established';status='Flutter third-party notice retained; inferred family provenance, not a byte-identical match';
 }
 else {origin='Not established by this review';status='HOLD: manual provenance review required';}
 result.push({file,bytes:bytes.length,sha256:hash,origin,status,templateSource:template??null,metadataBlocks:metadata});
}
await fs.writeFile('docs/publication/MEDIA_INVENTORY.json',JSON.stringify({review:'read-only media inspection; not a legal certification',files:result},null,2));
await fs.copyFile('C:/dev/flutter/LICENSE','docs/publication/FLUTTER_THIRD_PARTY_NOTICE.txt');
console.log(JSON.stringify({files:result.length,flutterTemplateMatches:result.filter(x=>x.templateSource).length,aiGenerated:result.filter(x=>x.file.startsWith('assets/images/rewards/')).length,held:result.filter(x=>x.status.startsWith('HOLD')).map(x=>x.file),metadataBlocks:result.filter(x=>x.metadataBlocks.length).map(x=>({file:x.file,blocks:x.metadataBlocks}))}));
