"""Build one offline handoff from tracked Markdown in a single commit."""
from pathlib import Path
from subprocess import check_output
import argparse, os, re
os.chdir(Path(__file__).resolve().parents[1])
parser = argparse.ArgumentParser()
parser.add_argument('model', choices=['claude','gemini','resume'])
parser.add_argument('task')
parser.add_argument('draft', nargs='?')
args = parser.parse_args()
if not re.fullmatch('[A-Za-z0-9_-]+',args.task):
    parser.error('Use a short task ID')
rev = check_output(['git','rev-parse','HEAD'],text=True).strip()
files = ['AGENTS.md','STATUS.md','docs/DECISIONS.md','docs/GDD.md']
if args.model=='resume':
    files += ['docs/PLAN.md','ai/README.md']
    job='Вернись к текущей задаче из STATUS.md. Назови ближайшее решение и начни обсуждение с автором.'
else:
    files.insert(0,args.model.upper()+'.md')
    job='Выполни независимый аудит по своей роли. Сначала укажи ID и коммит. Выдай до пяти замечаний по приоритету и вопросы автору. Правила ведения Git относятся к координатору.'
if args.draft:
    if not re.fullmatch(r'docs/[A-Za-z0-9_-]+\.md',args.draft):
        parser.error('Expected docs/name.md')
    files.append(args.draft)
    job+=' Главный предмет проверки — последний файл, пока черновик.'
parts=[f'# {args.task} · {args.model} · {rev}',job]
for file in files:
    parts.extend(['## '+file,check_output(['git','show',rev+':'+file],text=True)])
Path('out').mkdir(exist_ok=True)
out=Path('out')/f'{args.task}-{args.model}-{rev[:8]}.md'
out.write_text('\n\n'.join(parts),encoding='utf-8')
print(out)
