"""Read-only developer inspection; dnfile/dncil are optional local tooling."""
import sys, re, json, struct
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DLL = ROOT / 'builds/植物大战僵尸杂交版 v0.34.app/Contents/Resources/data_PlantsVsZombies_macos_arm64/PlantsVsZombies.dll'
sys.path.insert(0, '/private/tmp/pvz-trainer-work/pydeps')
import dnfile
from dncil.cil.body.reader import read_method_body_from_bytes
from dncil.clr.token import Token, StringToken

p = dnfile.dnPE(str(DLL), clr_lazy_load=True)
owners = {}
for t in p.net.mdtables.TypeDef:
    for m in t.MethodList: owners[(6, m.row_index)] = str(t.TypeName)
    for f in t.FieldList: owners[(4, f.row_index)] = str(t.TypeName)

def resolve(x):
    if isinstance(x, StringToken): return repr(p.net.user_strings.get(x.rid).value)
    if isinstance(x, Token):
        try:
            row = p.net.mdtables.tables[x.table].rows[x.rid - 1]
            if hasattr(row, 'Name'): return owners.get((x.table, x.rid), '') + '::' + str(row.Name)
            if hasattr(row, 'TypeName'): return str(row.TypeNamespace) + '.' + str(row.TypeName)
            if hasattr(row, 'Method'): return resolve(Token((row.Method.table.number << 24) | row.Method.row_index))
        except Exception: pass
    return str(x) if x is not None else ''

pattern = sys.argv[1] if len(sys.argv) > 1 else 'PacketRuntimeState'
methodpat = sys.argv[2] if len(sys.argv) > 2 else '.'
for t in p.net.mdtables.TypeDef:
    if not re.search(pattern, str(t.TypeName)): continue
    print('\nTYPE', str(t.TypeNamespace) + '.' + str(t.TypeName))
    print('FIELDS', ', '.join(str(f.row.Name) for f in t.FieldList))
    for mi in t.MethodList:
        m = mi.row
        if methodpat != 'LIST' and not re.search(methodpat, str(m.Name)): continue
        print('\nMETHOD', m.Name, 'RVA', hex(m.Rva))
        if m.Rva and methodpat != 'LIST':
            body = read_method_body_from_bytes(p.get_data(m.Rva))
            for ins in body.instructions: print(f'{ins.offset:04x} {str(ins.opcode):18} {resolve(ins.operand)}')
