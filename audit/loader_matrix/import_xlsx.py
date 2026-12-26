"""Rebuild the portable baseline from the user's workbook. No macros or formulas executed."""
import argparse, collections, json, pathlib
def read(file):
    import openpyxl
    book=openpyxl.load_workbook(file, read_only=True, data_only=True)
    rows = [dict(zip(('mc','kind','loader','category','level'),row)) for row in list(book['加载器明细'].values)[1:]]
    totals={(k,n):v for k,n,v in list(book['数量统计'].values)[1:]}
    if (len(rows)!=560 or len({r['mc'] for r in rows})!=105 or len(totals)!=17 or
        len({(r['mc'],r['loader']) for r in rows})!=len(rows) or
        collections.Counter((r['kind'],r['loader']) for r in rows)!=totals or
        any(r['level'] not in ('L0','L1') for r in rows)):
        raise ValueError('Workbook changed. Review the new candidate baseline before importing.')
    return rows
if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('workbook')
    rows=read(parser.parse_args().workbook)
    pathlib.Path(__file__).with_name('baseline.json').write_text('[\n'+',\n'.join('  '+json.dumps(r,ensure_ascii=False) for r in rows)+'\n]\n')
