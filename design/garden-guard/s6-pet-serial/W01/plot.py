"""Plot only the synthetic cases in the W01 test report. No external resources."""
from pathlib import Path
import json,sys,xml.etree.ElementTree as xml

def sheet(rows, ok):
    title='W01  /  站位通过' if ok else 'W01  /  放弃候选'
    sub='坐标单位：虚拟物理像素    ·    空心点为出发脚点，实心点为候选脚点    ·    不代表路线或原生命中'
    root=xml.Element('svg',{'xmlns':'http://www.w3.org/2000/svg','width':'1280','height':'1000','viewBox':'0 0 1280 1000','font-family':'Microsoft YaHei, sans-serif'})
    def text(x,y,words,f=15,col='#223949',w=400):
        xml.SubElement(root,'text',x=str(x),y=str(y),fill=col,**{'font-size':str(f),'font-weight':str(w)}).text=words
    def rect(x,y,a,b,c,stroke='none',dash='none',radius=0):
        assert 0<=x<=x+a<=1280.001 and 0<=y<=y+b<=1000.001
        xml.SubElement(root,'rect',x=str(x),y=str(y),width=str(a),height=str(b),fill=c,stroke=stroke,rx=str(radius),
                       **{'stroke-width':'1.7','stroke-dasharray':dash})
    def dot(x,y,r,ink,line):
        xml.SubElement(root,'circle',cx=str(x),cy=str(y),r=str(r),fill=ink,stroke=line,**{'stroke-width':'2.5'})
    rect(0,0,1280,1000,'#edf2f3')
    text(40,50,title,28,w=700)
    text(365,46,sub,16,'#4b6275')
    for n,(name,colour) in enumerate([('工作区','#fffdf7'),('任务栏','#425565'),('窗口','#adcee7'),('图标','#f6c965'),
                                       ('避让带','#ffada2'),('保留画布','#ceefe6'),('实体估计','#139081')]):
        x=42+173*n
        rect(x,79,25,16,colour,'#8599a5',radius=3)
        text(x+34,93,name)
    names={'negative':('负原点 · 窗口左侧','保留整窗，再留 8 px'),
           'shift':('多一个图标 · 同边上移','脚点沿同一侧向上移动 83 px'),
           'removed':('目标已移除','只剩图标，不自动替换成新目标'),
           'overlap':('两个矩形相交','未知遮挡次序，不猜可见边沿'),
           'icon':('125% 雾团 · 图标右侧','小数脚点不提前取整，留 10 px'),
           'no_edge':('四边都不足','能放下身体也不能只按实体框计算'),
           'exact_fit':('右侧任务栏 · 刚好放下','左侧宽度 244 = 236 + 8 px'),
           'one_px_short':('与上一组仅差 1 px','左侧宽度 243 < 236 + 8 px')}
    selected=[r for r in rows if ('foot' in r)==ok]
    assert len(selected)==4
    for n,d in enumerate(selected):
        u=32+(n%2)*616
        v=124+(n//2)*430
        label,caption=names[d['case']]
        rect(u,v,600,413,'#ffffff','#dbe4e8',radius=16)
        text(u+20,v+34,label,21,w=700)
        text(u+420,v+34,d['outcome'].upper(),16,'#11806d' if ok else '#a0483b',600)
        ox,oy,W,H=d['screen']
        scale=min(546/W,278/H)
        L=u+(600-W*scale)/2
        T=v+53+(278-H*scale)/2
        def px(x,y):return L+scale*(x-ox),T+scale*(y-oy)
        def patch(box,c,stroke='none',dash='none'):
            x,y,w,h=box
            lo=max(x,ox); top=max(y,oy); hi=min(x+w,ox+W); bottom=min(y+h,oy+H)
            rect(*px(lo,top),scale*(hi-lo),scale*(bottom-top),c,stroke,dash)
        patch(d['screen'],'#425565','#304556')
        patch(d['work'],'#fffdf7','#90a9b9')
        for item in d['items']:
            patch(item['avoid'],'#ffada2')
            patch(item['rect'],'#adcee7' if item['kind']=='window' else '#f6c965','#507e9b' if item['kind']=='window' else '#936d29')
        if ok:
            patch(d['canvas'],'#ceefe6','#288978','6 4')
            patch(d['body'],'#139081','#126d64')
        dot(*px(*d['from']),6.5,'none','#365879')
        if ok:
            dot(*px(*d['foot']),4.5,'#821c54','#ffffff')
        text(u+21,v+360,caption,16,w=600)
        coords='原点 ('+str(ox)+', '+str(oy)+')'
        if ok:
            coords+='    ·    脚点 ('+', '.join('%g'%z for z in d['foot'])+')'
        else:
            coords+='    ·    未保留脚点或旧站位'
        text(u+21,v+388,coords,15,'#506978')
    xml.indent(root)
    return xml.tostring(root,encoding='utf-8',xml_declaration=True)

if __name__=='__main__':
    source=Path(sys.argv[1])
    data=json.loads(source.read_text('utf8'))
    assert not data['failures'] and data['matrix']==1024 and len(data['cases'])==8
    for ok,name in ((True,'stations.svg'),(False,'refusals.svg')):
        blob=sheet(data['cases'],ok)
        node=xml.fromstring(blob)
        assert len(node.findall('{*}circle'))==(8 if ok else 4)
        (source.parent/name).write_bytes(blob)
