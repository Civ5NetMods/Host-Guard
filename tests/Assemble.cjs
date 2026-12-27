'use strict';
// Exercise the packaged Host Guard with the current loader's UI and a local test catalog.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const [loader,game]=process.argv.slice(2);
const get=file=>fs.readFileSync(file,'utf8').replace(/\r\n/g,'\n');
const pack=path.resolve(__dirname,'../out/package/Host Guard');
const lab=path.resolve(__dirname,'../out/catalog-lab');
const payload=get(path.join(loader,'out/installer/Payload.cs'));
const items=Object.fromEntries([...payload.matchAll(/^\{"([^"]+)",Convert.FromBase64String\("(.+)"\)/gm)]
  .map(m=>[m[1],Buffer.from(m[2],'base64').toString('utf8')]));
const helper='12b7b28e-4384-4337-bdca-855387c8b75e';
const key='__Civ5ModLoader_'+helper.replaceAll('-','_');
const catalogPath=path.join(lab,'FixtureCatalog.dll');
const parts=[];
function value(n,s){
 assert(!s.includes(']====]'));
 parts.push('local '+n+'=[====['+s+']====]');
}
const fill=s=>s.replaceAll('@REG@','test').replaceAll('@CATALOG@',catalogPath);
value('key',key);value('helper',helper);value('catalogPath',catalogPath);
value('action',fill(items.action));
value('main',fill(items['MainMenu.lua'])+get(path.join(game,'Assets/UI/FrontEnd/MainMenu.lua')).replace(/^\uFEFF/,''));
value('testdir',path.join(lab,'MODS')+path.sep);
value('sample',get(path.join(lab,'MODS/Sample-10/C5MLSampleSession.lua')));
value('dll',path.join(lab,'MODS/First package - renamed/Civ5HostGuard.dll'));
parts.push('local readCatalog=assert(package.loadlib(catalogPath,"luaopen_C5MLCatalog"))');
for(const [id,screen,fn] of [['hostCode','MPGameSetupScreen','cmlHost'],['savedCode','LoadMenu','cmlHost'],['cancelCode','JoiningRoom','cmlDispatch'],['panelCode','StagingRoom','cmlDispatch']]){
 value(id,fill(items[screen+'.lua'])+'\nreturn '+fn);
}
for(const [id,f] of [['lobby','Lobby.lua'],['session','Session.lua'],['xml','Lobby.xml'],['gameXml','Session.xml']])
 value(id,get(path.join(pack,'C5MLHostGuard'+f)));
parts.push(get(path.join(__dirname,'Scenarios.lua')).replace(/-- @test (\w+\.lua)/g,(_,name)=>get(path.join(__dirname,name))));
process.stdout.write(Buffer.from(parts.join('\n')).toString('base64'));
