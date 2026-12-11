'use strict';
// ZIP inventory derived from REAlity-Offline.html. Never extracts entries.
const textDecoder = new TextDecoder('utf-8',{fatal:false});
function readZIP(bytes) {
    const files = [], warnings = [];
    const v = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
    // ZIP end of central directory must reside within the last 65557 bytes.
    let eocd = -1;
    for (let i = Math.max(0, bytes.length - 65557); i <= bytes.length - 22; i++) {
        if (v.getUint32(i, true) === 0x06054b50 && i + 22 + v.getUint16(i + 20,true) === bytes.length)
            eocd = i;
    }
    if (eocd < 0)
        return { files, warnings: ['ZIP end-of-central-directory record unavailable'] };
    const entryCount = v.getUint16(eocd + 10, true), offset = v.getUint32(eocd + 16, true);
    if (entryCount === 0xffff || offset === 0xffffffff)
        return { files, warnings: ['ZIP64 inventory is not supported in this Android preview'] };
    let cursor = offset;
    for (let i = 0; i < Math.min(entryCount, 3000); i++) {
        if (cursor + 46 > bytes.length || v.getUint32(cursor, true) !== 0x02014b50) {
            warnings.push('Incomplete or inconsistent ZIP central directory');
            break;
        }
        const flags = v.getUint16(cursor + 8, true), crc = v.getUint32(cursor + 16, true);
        const comp = v.getUint32(cursor + 20, true), size = v.getUint32(cursor + 24, true);
        const n = v.getUint16(cursor + 28, true), extra = v.getUint16(cursor + 30, true), comment = v.getUint16(cursor + 32, true);
        if (cursor + 46 + n + extra + comment > bytes.length) {
            warnings.push('Truncated ZIP entry');
            break;
        }
        const nameBytes = bytes.subarray(cursor + 46, cursor + 46 + n);
        const name = textDecoder.decode(nameBytes.subarray(0,512));
        const unsafe = name.startsWith('/') || name.startsWith('\\') || /^[a-z]:/i.test(name) || name.replace(/\\/g, '/').split('/').includes('..');
        files.push({ path: name, size, compressed_size: comp, crc32: crc.toString(16).padStart(8, '0'), is_directory: name.endsWith('/'), encrypted: !!(flags & 1), unsafe_path: unsafe });
        if (unsafe)
            warnings.push(`Unsafe archive entry: ${name}`);
        if (size > 10 * 1024 * 1024 && size > 100 * Math.max(comp, 1))
            warnings.push(`Possible archive bomb: ${name}`);
        cursor += 46 + n + extra + comment;
    }
    if (entryCount > 3000)
        warnings.push('Archive inventory truncated at 3,000 entries');
    return { files, warnings };
}

async function inspect(file) {
  if(file.size > 32*1024*1024) throw Error('File exceeds 32 MiB.');
  const bytes = new Uint8Array(await file.arrayBuffer());
  if(bytes.byteLength > 32*1024*1024) throw Error('File exceeds 32 MiB.');
  const hash = Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)),
    b=>b.toString(16).padStart(2,'0')).join('');
  const zip = bytes.length>=4 && bytes[0]===80 && bytes[1]===75 &&
    ((bytes[2]===3&&bytes[3]===4)||(bytes[2]===5&&bytes[3]===6));
  if(!zip) return { hash, files:[], warnings:['Not a supported ZIP-based archive. Fingerprint only.'] };
  return {hash,...readZIP(bytes)};
}
if (typeof document !== 'undefined') {
 const picker=document.querySelector('#file'), result=document.querySelector('#result');
 let ticket=0;
 picker.addEventListener('change',async()=>{
   const current=++ticket;
   const file=picker.files[0];
   if(!file){result.textContent='';return;}
   result.textContent='Inspecting locally…';
   try{
     const info=await inspect(file);
     if(current!==ticket)return;
     result.textContent=['SHA-256: '+info.hash,'Archive entries: '+info.files.length,
      ...info.warnings.slice(0,30),...info.files.map(f=>f.path+' ('+f.size+' bytes)')].join('\n');
   }catch(error){if(current===ticket)result.textContent=String(error.message||error);}
 });
}
