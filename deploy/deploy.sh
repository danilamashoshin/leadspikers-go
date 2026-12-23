#!/bin/bash
# Leadspikers: новая страница /cases/ + удаление прямых ссылок на Telegram. Бэкап делается первым.
set -euo pipefail
ROOT=$(dirname "$(find /var/www -maxdepth 4 -name lead.php 2>/dev/null | head -1)")
[ -f "$ROOT/cases/index.html" ] || { echo "Не нашла корень сайта (lead.php + cases/)"; exit 1; }
echo "Корень сайта: $ROOT"
TS=$(date +%Y%m%d-%H%M%S); mkdir -p /root/backups
tar czf /root/backups/leadspikers-site-$TS.tgz -C "$ROOT" .
echo "Бэкап: /root/backups/leadspikers-site-$TS.tgz"
BASE=https://raw.githubusercontent.com/danilamashoshin/leadspikers-go/site-deploy-cases/deploy
curl -fsSL "$BASE/cases/index.html" -o /tmp/ls_cases.html
grep -q 'kx-case' /tmp/ls_cases.html || { echo "Файл страницы не скачался"; exit 1; }
cp /tmp/ls_cases.html "$ROOT/cases/index.html"
mkdir -p "$ROOT/assets/img/logos"
for n in performia osintsev sona iautomatica tlc paracels; do
  f="$ROOT/assets/img/logos/rx-$n.webp"
  [ -s "$f" ] || { curl -fsSL "$BASE/logos/rx-$n.webp.b64" | base64 -d > "$f"; chmod 644 "$f"; }
done
python3 - "$ROOT" <<'PY'
import os,re,sys
root=sys.argv[1]; changed=[]
pat_tail=re.compile(r'\s*Или напишите сразу в(?:&nbsp;|\s)<a [^>]*href="https?://t\.me/[^"]*"[^>]*>.*?</a>\.?',re.S)
pat_a=re.compile(r'<a ([^>]*?)href="https?://t\.me/[^"]*"([^>]*)>(.*?)</a>',re.S)
def fix(m):
    pre,post,inner=m.group(1),m.group(2),m.group(3)
    attrs=re.sub(r'\s*(target|rel)="[^"]*"','',pre+post)
    if re.search(r'telegram|телеграм',re.sub(r'<[^>]+>','',inner),re.I) or not re.sub(r'<[^>]+>','',inner).strip():
        inner='Оставить заявку'
    return '<a '+attrs.strip()+(' ' if attrs.strip() else '')+'href="/#lead">'+inner+'</a>'
for d,_,fs in os.walk(root):
    for f in fs:
        if not f.endswith('.html'): continue
        p=os.path.join(d,f); s=open(p,encoding='utf-8',errors='surrogateescape').read()
        n=pat_tail.sub('',s); n=pat_a.sub(fix,n)
        if n!=s:
            open(p,'w',encoding='utf-8',errors='surrogateescape').write(n); changed.append(p)
print('Убрала ссылки на Telegram в файлах:',len(changed)); [print('  ',c) for c in changed]
PY
echo "--- Остатки t.me (должно быть пусто):"
grep -rn 't\.me/' --include=*.html --include=*.js "$ROOT" | cut -c1-200 || echo "НЕТ ССЫЛОК НА TELEGRAM"
echo "--- Проверка страницы:"; curl -s -o /dev/null -w "cases HTTP %{http_code}\n" https://leadspikers.com/cases/ || true
echo "ГОТОВО. Откат: tar xzf /root/backups/leadspikers-site-$TS.tgz -C $ROOT"
