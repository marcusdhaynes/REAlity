const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm'),crypto=require('node:crypto');
const scope={TextDecoder,crypto:crypto.webcrypto};vm.createContext(scope);vm.runInContext(fs.readFileSync(__dirname+'/app/src/main/assets/inspector.js','utf8'),scope);
const one=Buffer.alloc(30);one.writeUInt32LE(0x04034b50);
const name=Buffer.from('../literal-<tag>.txt');
const header=Buffer.alloc(46);header.writeUInt32LE(0x02014b50);header.writeUInt16LE(name.length,28);header.writeUInt32LE(12,24);
const end=Buffer.alloc(22);end.writeUInt32LE(0x06054b50);end.writeUInt16LE(1,8);end.writeUInt16LE(1,10);end.writeUInt32LE(header.length+name.length,12);end.writeUInt32LE(one.length,16);
test('owned synthetic ZIP fingerprint and literal directory, no extraction',async()=>{
 const raw=Buffer.concat([one,header,name,end]);const r=await scope.inspect(new File([raw],'example.zip'));
 assert.equal(r.hash,crypto.createHash('sha256').update(raw).digest('hex'));
 assert.equal(r.files[0].path,'../literal-<tag>.txt');assert.equal(r.files[0].unsafe_path,true);
 assert.match(r.warnings[0],/Unsafe/);
});
test('unknown data is fingerprint only, false EOCD and oversized files fail closed',async()=>{
 const unknown=await scope.inspect(new File(['demo'],'example.bin'));assert.equal(unknown.files.length,0);
 const broken=await scope.inspect(new File([Buffer.concat([one,end,Buffer.from([1])])],'broken.zip'));assert.equal(broken.files.length,0);
 await assert.rejects(scope.inspect({size:33554433,arrayBuffer(){throw Error('should not be read')}}),/32 MiB/);
});
test('offline manifest, no bridges, only two virtual route assets',()=>{
 const read=(file)=>fs.readFileSync(__dirname+'/app/src/main/'+file,'utf8');
 const xml=read('AndroidManifest.xml'),java=read('java/com/reality/offline/archive/MainActivity.java');
 assert.doesNotMatch(xml,/uses-permission|INTERNET/);assert.doesNotMatch(java,/addJavascriptInterface|evaluateJavascript/);
 assert.match(java,/setBlockNetworkLoads\(true\)/);assert.match(java,/EXTRA_LOCAL_ONLY/);
 assert.match(read('assets/index.html'),/connect-src 'none'/);
});
