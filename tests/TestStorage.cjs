// Isolated persistence test using Civ V's SimpleValues schema and synthetic names.
'use strict';
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const {DatabaseSync}=require('node:sqlite');
const [action,text,kind]=process.argv.slice(2);
const file=path.resolve(__dirname,'../out/native/TestNames.sqlite');
const key=kind==='leavers'?'Leavers':'Names_76561198157546798';
if(action==='write'){
  const db=new DatabaseSync(file);
  db.exec('CREATE TABLE IF NOT EXISTS SimpleValues(Name TEXT Primary Key, Value VARIANT)');
  const value=Buffer.from(text,'hex').toString('utf8');
  assert(value.startsWith(kind==='leavers'?'HG1\n':'HG1\n007\n'));
  db.prepare('INSERT OR REPLACE INTO SimpleValues(Name,Value) VALUES (?,?)').run(key,value);
  db.close();
}else if(action==='read'){
  const db=new DatabaseSync(file,{readOnly:true});
  const row=db.prepare('SELECT Value FROM SimpleValues WHERE Name=?').get(key);
  db.close();
  process.stdout.write(Buffer.from(row.Value,'utf8').toString('hex'));
}else throw Error('Bad mode');
