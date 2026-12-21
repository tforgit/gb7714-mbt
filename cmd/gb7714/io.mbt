///|
/// Return [text, error] so a failed read never looks like an empty file.
extern "js" fn read_file(path : String) -> FixedArray[String] =
  #| function(path) {
  #|   try {
  #|     const fs = process.getBuiltinModule('fs');
  #|     const bytes = fs.readFileSync(path === '-' ? 0 : path);
  #|     return [new TextDecoder('utf-8', {fatal:true}).decode(bytes), ''];
  #|   } catch(e) { return ['', e.message]; }
  #| }

///|
/// Write to an exclusive sibling first. Reject aliases of the input, symlinks and devices.
extern "js" fn write_file(
  inputs : FixedArray[String],
  path : String,
  text : String,
) -> String =
  #| function(inputs,path,text) {
  #|   const fs = process.getBuiltinModule('fs');
  #|   const tmp = path + '.gb7714-' + process.pid;
  #|   let fd;
  #|   try {
  #|     const dest = fs.lstatSync(path, {throwIfNoEntry:false, bigint:true});
  #|     if (dest) {
  #|       if (!dest.isFile()) return '需要普通文件路径';
  #|
  #|       for (const input of inputs) {
  #|         const original = input === '-' ? fs.fstatSync(0, {bigint:true}) : fs.statSync(input, {bigint:true});
  #|         if (dest.dev === original.dev && dest.ino === original.ino) return '输入与输出是同一文件';
  #|       }
  #|     }
  #|     fd = fs.openSync(tmp,'wx',0o600);
  #|     try { fs.writeFileSync(fd,text); } finally { fs.closeSync(fd); }
  #|     fs.renameSync(tmp,path);
  #|     return '';
  #|   } catch(e) {
  #|     if (fd !== undefined) { try { fs.unlinkSync(tmp); } catch {} }
  #|     return e.message;
  #|   }
  #| }

///|
extern "js" fn stderr(text : String) -> Unit =
  #| (text) => { process.stderr.write(text + '\n'); }

///|
/// Let Node drain pipes before exiting, even for a long diagnostic report.
extern "js" fn set_status(code : Int32) -> Unit =
  #| (code) => { process.exitCode = code; }

///|
/// Match all explicitly read files in the root's path convention. Keep the
/// original CLI paths for write protection. No inferred file is opened.
extern "js" fn aux_name(root : String, file : String) -> String =
  #| function(root, file) {
  #|   if (file === '-') return file;
  #|   const path = process.getBuiltinModule('path');
  #|   // On macOS tmpdir() may return /var/... while cwd() uses /private/var/...
  #|   // Resolve the parent of the supplied file only. Preserve its include name.
  #|   let dir = path.dirname(file);
  #|   try { dir = process.getBuiltinModule('fs').realpathSync.native(dir); } catch {}
  #|   const absolute = path.resolve(dir, path.basename(file));
  #|   const id = path.isAbsolute(root) ? absolute : path.relative(process.cwd(), absolute);
  #|   return id.split(path.sep).join('/');
  #| }
