import json,subprocess,time
def curl(*a):
    return json.loads(subprocess.run(['curl','-sS',*a],capture_output=True,text=True).stdout)
def up(path,kind,mime,name):
    op=curl('-X','POST','https://apis.roblox.com/assets/v1/assets','--form-string','request='+json.dumps({"assetType":kind,"displayName":name,"description":"scenery","creationContext":{"creator":{"userId":"2450099843"}}}),'-F',f'fileContent=@{path};type={mime}')
    if 'path' not in op: return op
    for _ in range(60):
        time.sleep(3); r=curl('https://apis.roblox.com/assets/v1/'+op['path'])
        if r.get('done'): return r.get('response',{}).get('assetId') or r
    return op
ids={}
for n in ["lantern","car","barrel","deadtree","sandbags","rock","grave"]:
    ids[n]=up(n+".glb","Model","model/gltf-binary","dr "+n); print(n,ids[n],flush=True)
    if not isinstance(ids[n],str): break
for n in ["ground_color","ground_normal","ground_rough"]:
    ids[n]=up(n+".png","Image","image/png","dr "+n); print(n,ids[n],flush=True)
json.dump(ids,open("ids.json","w"))
