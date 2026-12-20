#!/usr/bin/env python3
"""Generate a single-file HTML reader from the Markdown user docs.

Usage:
    python3 build-html.py [output.html]      # default: ./index.html
The Markdown files in this directory remain the source of truth.
"""
import json
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
ORDER = [
    "README.md",
    "01-overview.md",
    "02-getting-started.md",
    "03-features.md",
    "04-custom-build.md",
    "05-theme.md",
    "06-hub-content.md",
    "07-mcp-skill.md",
    "08-network-scheduler.md",
]

docs = []
for name in ORDER:
    p = HERE / name
    if not p.exists():
        continue
    text = p.read_text(encoding="utf-8")
    title = next((l[2:].strip() for l in text.splitlines() if l.startswith("# ")), name)
    docs.append({"id": name, "title": title, "text": text})

TEMPLATE = r"""<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>WrtAfterAI 使用与定制文档</title>
<style>
:root[data-theme="dark"]{
  --bg:#0B0E14; --surface:#111823; --surface2:#182231; --surface3:#1E2A3B;
  --text:#F5F7FA; --muted:#93A1B5; --border:#27344A;
  --accent:#FF7A29; --cyan:#2DD4FF; --code:#0E1520; --mark:#5A3A12;
}
:root[data-theme="light"]{
  --bg:#F5F7FA; --surface:#FFFFFF; --surface2:#F0F4F9; --surface3:#E7EDF5;
  --text:#0B0E14; --muted:#5A6577; --border:#D8E1EC;
  --accent:#E8681A; --cyan:#0E86AE; --code:#EEF2F7; --mark:#FFE2B8;
}
*{box-sizing:border-box}
html,body{margin:0;padding:0;height:100%}
body{background:var(--bg);color:var(--text);font:14px/1.75 -apple-system,BlinkMacSystemFont,"Segoe UI","PingFang SC","Microsoft YaHei",sans-serif}
a{color:var(--cyan);text-decoration:none}
a:hover{text-decoration:underline}
code{background:var(--code);padding:1px 5px;border-radius:4px;font:12.5px/1.5 ui-monospace,SFMono-Regular,Consolas,monospace;color:var(--cyan)}
pre{background:var(--code);border:1px solid var(--border);border-radius:10px;padding:14px 16px;overflow-x:auto;margin:14px 0}
pre code{background:none;padding:0;color:var(--text)}
table{border-collapse:collapse;width:100%;margin:14px 0;font-size:13px;display:block;overflow-x:auto}
th,td{border:1px solid var(--border);padding:8px 11px;text-align:left;vertical-align:top}
th{background:var(--surface2);color:var(--text);font-weight:600;white-space:nowrap}
tr:nth-child(even) td{background:var(--surface)}
blockquote{margin:14px 0;padding:10px 16px;border-left:3px solid var(--accent);background:var(--surface2);border-radius:0 8px 8px 0;color:var(--muted)}
blockquote p{margin:4px 0}
h1,h2,h3,h4{line-height:1.35;margin:1.6em 0 .6em;font-weight:650}
h1{font-size:26px;color:var(--text);border-bottom:2px solid var(--accent);padding-bottom:12px;margin-top:0}
h2{font-size:20px;color:var(--accent)}
h3{font-size:16px;color:var(--cyan)}
h4{font-size:14px;color:var(--muted)}
ul,ol{padding-left:22px;margin:10px 0}
li{margin:4px 0}
hr{border:0;border-top:1px solid var(--border);margin:22px 0}
strong{color:var(--text)}
mark{background:var(--mark);color:var(--text);border-radius:3px;padding:0 2px}

/* layout */
#app{display:flex;min-height:100vh}
#side{width:268px;flex:0 0 268px;background:var(--surface);border-right:1px solid var(--border);position:sticky;top:0;height:100vh;overflow-y:auto;padding:18px 14px}
#side .brand{font-size:16px;font-weight:700;letter-spacing:.3px;margin:0 0 4px}
#side .brand em{color:var(--accent);font-style:normal}
#side .sub{color:var(--muted);font-size:11.5px;margin-bottom:18px;line-height:1.6}
#side .navlabel{color:var(--muted);font-size:11px;text-transform:uppercase;letter-spacing:1px;margin:16px 6px 8px}
#nav a{display:block;padding:8px 10px;border-radius:8px;color:var(--muted);font-size:13px;margin-bottom:3px;border:1px solid transparent}
#nav a:hover{background:var(--surface2);color:var(--text);text-decoration:none}
#nav a.active{background:var(--surface3);color:var(--accent);border-color:var(--border);font-weight:600}
#nav a .n{display:inline-block;width:22px;color:var(--cyan);font:11px ui-monospace,monospace}
#main{flex:1;min-width:0;padding:0 0 80px}
#top{position:sticky;top:0;z-index:5;background:var(--bg);border-bottom:1px solid var(--border);padding:12px 28px;display:flex;gap:12px;align-items:center;flex-wrap:wrap}
#top .t{font-size:13px;color:var(--muted);margin-right:auto}
#top .t b{color:var(--text)}
#q{background:var(--surface2);border:1px solid var(--border);color:var(--text);border-radius:8px;padding:7px 11px;font-size:13px;width:210px;outline:none}
#q:focus{border-color:var(--cyan)}
button.tb{background:var(--surface2);border:1px solid var(--border);color:var(--text);border-radius:8px;padding:7px 12px;font-size:12.5px;cursor:pointer}
button.tb:hover{border-color:var(--accent)}
.doc{max-width:1040px;margin:0 auto;padding:26px 34px 10px;border-bottom:1px solid var(--border)}
.doc:last-child{border-bottom:0}
.doc .fn{font:11px ui-monospace,monospace;color:var(--muted);letter-spacing:.5px;margin-bottom:10px}
.doc .fn span{color:var(--accent)}
#status{color:var(--muted);font-size:12px;padding:0 34px 20px;max-width:1040px;margin:0 auto}
#foot{max-width:1040px;margin:0 auto;padding:18px 34px 40px;color:var(--muted);font-size:12px;border-top:1px solid var(--border)}
@media(max-width:900px){
  #app{display:block}
  #side{position:static;width:auto;height:auto;border-right:0;border-bottom:1px solid var(--border);padding:14px}
  #nav{display:grid;grid-template-columns:repeat(auto-fit,minmax(180px,1fr));gap:4px}
  #side .navlabel{display:none}
  .doc{padding:20px 18px}
  #top{padding:10px 16px}
  #foot{padding:18px}
}
</style>
</head>
<body>
<div id="app">
  <aside id="side">
    <div class="brand">Wrt<em>AfterAI</em> · 使用文档</div>
    <div class="sub">怎么用 / 怎么按自己的需要重新编译<br>当前版本 26Q4 · 主题 0.3.7</div>
    <div class="navlabel">章节</div>
    <div id="nav"></div>
    <div class="navlabel">说明</div>
    <div class="sub" style="margin:0 6px">Markdown 源文件在主仓 <code style="font-size:11px">gh-pages</code> 分支的 <code style="font-size:11px">docs/</code>，本页由 <code style="font-size:11px">build-html.py</code> 自动生成，内容同源。</div>
  </aside>
  <div id="main">
    <div id="top">
      <div class="t"><b>WrtAfterAI 使用与定制文档</b> · 共 <span id="cnt">0</span> 篇</div>
      <input id="q" placeholder="全文搜索（回车定位）" autocomplete="off">
      <button class="tb" id="theme">切换明暗</button>
      <button class="tb" id="topbtn">回到顶部</button>
    </div>
    <div id="content"></div>
    <div id="status"></div>
    <div id="foot">WrtAfterAI · based on ImmortalWrt 25.12 · GPLv2 · 文档位于 gh-pages 分支，官网 wrt.afterai.tech 以本目录为文档源</div>
  </div>
</div>

<script>
const DOCS = __DOCS_JSON__;

function esc(s){return s.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;');}
function inline(s){
  return esc(s)
    .replace(/`([^`]+)`/g,'<code>$1</code>')
    .replace(/\*\*([^*]+)\*\*/g,'<strong>$1</strong>')
    .replace(/\[([^\]]+)\]\(([^)]+)\)/g,function(_,a,b){return '<a href="'+b+'" target="_blank" rel="noopener">'+a+'</a>';});
}
function isFence(l){return /^\s*```/.test(l);}
function isTableSep(l){return /^\s*\|[\s:|\-]+\|\s*$/.test(l);}
function cells(l){return l.trim().replace(/^\|/,'').replace(/\|$/,'').split('|').map(function(c){return c.trim();});}
function md2html(md){
  const L=md.split('\n'), out=[]; let i=0;
  while(i<L.length){
    const l=L[i];
    if(isFence(l)){ const b=[]; i++; while(i<L.length&&!isFence(L[i])){b.push(L[i]);i++;} i++; out.push('<pre><code>'+esc(b.join('\n'))+'</code></pre>'); continue; }
    let m=l.match(/^(#{1,6})\s+(.*)$/);
    if(m){ const h=m[1].length; out.push('<h'+h+'>'+inline(m[2])+'</h'+h+'>'); i++; continue; }
    if(/^\s*\|/.test(l) && i+1<L.length && isTableSep(L[i+1])){
      const head=cells(l); i+=2; const rows=[];
      while(i<L.length && /^\s*\|/.test(L[i])){ rows.push(cells(L[i])); i++; }
      let t='<table><thead><tr>'+head.map(function(c){return '<th>'+inline(c)+'</th>';}).join('')+'</tr></thead><tbody>';
      rows.forEach(function(r){ t+='<tr>'+r.map(function(c){return '<td>'+inline(c)+'</td>';}).join('')+'</tr>'; });
      out.push(t+'</tbody></table>'); continue;
    }
    if(/^>\s?/.test(l)){ const b=[]; while(i<L.length&&/^>\s?/.test(L[i])){ b.push(L[i].replace(/^>\s?/,'')); i++; } out.push('<blockquote>'+md2html(b.join('\n'))+'</blockquote>'); continue; }
    const ul=/^\s*[-*]\s+/.test(l), ol=/^\s*\d+\.\s+/.test(l);
    if(ul||ol){ const b=[]; while(i<L.length&&(/^\s*[-*]\s+/.test(L[i])||/^\s*\d+\.\s+/.test(L[i]))){ b.push(L[i].replace(/^\s*(?:[-*]|\d+\.)\s+/,'')); i++; } out.push('<'+(ol?'ol':'ul')+'>'+b.map(function(x){return '<li>'+inline(x)+'</li>';}).join('')+'</'+(ol?'ol':'ul')+'>'); continue; }
    if(/^\s*---+\s*$/.test(l)){ out.push('<hr>'); i++; continue; }
    if(!l.trim()){ i++; continue; }
    const b=[l]; i++;
    while(i<L.length && L[i].trim() && !/^(#{1,6}\s|\s*```|\s*\||>|\s*[-*]\s|\s*\d+\.\s|\s*---+\s*$)/.test(L[i])){ b.push(L[i]); i++; }
    out.push('<p>'+inline(b.join(' '))+'</p>');
  }
  return out.join('\n');
}

const nav=document.getElementById('nav'), content=document.getElementById('content');
document.getElementById('cnt').textContent=DOCS.length;
DOCS.forEach(function(d,idx){
  const a=document.createElement('a');
  a.href='#doc-'+idx; a.dataset.i=idx;
  a.innerHTML='<span class="n">'+(idx===0?'00':String(idx).padStart(2,'0'))+'</span>'+esc(d.title.replace(/^\d+\s*/,''));
  a.onclick=function(e){e.preventDefault();document.getElementById('doc-'+idx).scrollIntoView({behavior:'smooth',block:'start'});setActive(idx);};
  nav.appendChild(a);
  const s=document.createElement('section');
  s.className='doc'; s.id='doc-'+idx;
  s.innerHTML='<div class="fn">gh-pages/docs/<span>'+esc(d.id)+'</span></div>'+md2html(d.text);
  content.appendChild(s);
});
function setActive(i){[].forEach.call(nav.children,function(a,k){a.classList.toggle('active',k===i);});}
setActive(0);

/* theme */
const root=document.documentElement;
function setTheme(t){root.setAttribute('data-theme',t);try{localStorage.setItem('wa-docs-theme',t);}catch(e){}}
setTheme((function(){try{return localStorage.getItem('wa-docs-theme')||'dark';}catch(e){return 'dark';}})());
document.getElementById('theme').onclick=function(){setTheme(root.getAttribute('data-theme')==='dark'?'light':'dark');};
document.getElementById('topbtn').onclick=function(){window.scrollTo({top:0,behavior:'smooth'});setActive(0);};

/* search: highlight text nodes + report counts */
function clearMarks(){
  [].forEach.call(document.querySelectorAll('#content mark'),function(m){const t=document.createTextNode(m.textContent);m.parentNode.replaceChild(t,m);});
  document.getElementById('status').textContent='';
}
function highlight(term){
  clearMarks(); if(!term){return;}
  const re=new RegExp(term.replace(/[.*+?^${}()|[\]\\]/g,'\\$&'),'gi'); let total=0, first=null;
  DOCS.forEach(function(d,idx){
    const sec=document.getElementById('doc-'+idx); const w=document.createTreeWalker(sec,NodeFilter.SHOW_TEXT,null,false); const nodes=[];
    while(w.nextNode()){const n=w.currentNode; if(n.parentNode&&/^(MARK|SCRIPT|STYLE|CODE)$/.test(n.parentNode.nodeName))continue; if(re.test(n.nodeValue)) nodes.push(n);}
    let c=0;
    nodes.forEach(function(n){
      const frag=document.createDocumentFragment(); let last=0, mm;
      re.lastIndex=0;
      while((mm=re.exec(n.nodeValue))!==null){
        frag.appendChild(document.createTextNode(n.nodeValue.slice(last,mm.index)));
        const mk=document.createElement('mark'); mk.textContent=mm[0]; frag.appendChild(mk);
        last=mm.index+mm[0].length; c++;
        if(!first) first=mk;
      }
      frag.appendChild(document.createTextNode(n.nodeValue.slice(last)));
      n.parentNode.replaceChild(frag,n);
    });
    total+=c;
  });
  document.getElementById('status').textContent=term?('搜索「'+term+'」：命中 '+total+' 处'+(first?'，已定位':'')):'';
  if(first) first.scrollIntoView({behavior:'smooth',block:'center'});
}
const qi=document.getElementById('q'); let timer;
qi.addEventListener('input',function(){clearTimeout(timer);timer=setTimeout(function(){highlight(qi.value.trim());},220);});
qi.addEventListener('keydown',function(e){if(e.key==='Enter'){e.preventDefault();highlight(qi.value.trim());}if(e.key==='Escape'){qi.value='';highlight('');}});
</script>
</body>
</html>
"""

html = TEMPLATE.replace("__DOCS_JSON__", json.dumps(docs, ensure_ascii=False))
out = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else HERE / "index.html"
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(html, encoding="utf-8")
print("WROTE", out, "docs=", len(docs), "bytes=", out.stat().st_size)
