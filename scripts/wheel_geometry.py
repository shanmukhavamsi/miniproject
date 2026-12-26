"""Calibrated tire volumes from the fifteen approved Mint GLB meshes.

Coordinates measured in the original asset local units, using the side-on
tire silhouette and the actual ground-contact vertices. A wheel pivots at
its real hub, never at the bounding box of arbitrary enclosed body islands.
"""
from math import hypot, atan2, pi

# Each end: (z, y, radius, inner side X, outer side X).
# Motorcycle X bounds are centered at 0 (inner ignored). For four-wheeled
# models both sides use the corresponding measured axle center.
CALIBRATION = {
 "black_crossover_suv": ((.572,-.175,.165,.249,.409),(-.592,-.177,.164,.249,.409)),
 "black_cruiser_motorcycle": ((.662,-.242,.292,0,.090),(-.664,-.242,.294,0,.108)),
 "black_sedan": ((.578,-.152,.156,.210,.369),(-.533,-.154,.154,.210,.369)),
 "black_suv": ((.583,-.236,.180,.232,.421),(-.533,-.236,.180,.232,.421)),
 "blue_motocross_bike": ((.633,-.346,.317,0,.080),(-.636,-.346,.317,0,.088)),
 "blue_pickup_truck": ((.635,-.222,.172,.201,.385),(-.536,-.221,.166,.201,.385)),
 "blue_sport_bike_motorcycle": ((.633,-.320,.323,0,.108),(-.633,-.323,.324,0,.148)),
 "cafe_racer_motorcycle": ((.640,-.265,.313,0,.085),(-.642,-.265,.313,0,.090)),
 "city_transit_bus": ((.503,-.237,.119,.158,.306),(-.444,-.241,.116,.094,.297)),
 "coach_tour_bus": ((.513,-.224,.109,.083,.210),(-.459,-.224,.109,.082,.210)),
 "green_sedan": ((.583,-.149,.155,.211,.370),(-.528,-.153,.150,.215,.370)),
 "indian_state_transport_bus": ((.524,-.516,.155,.281,.473),(-.443,-.516,.155,.281,.473)),
 "luxury_sleeper_bus": ((.488,-.258,.117,.123,.245),(-.435,-.260,.116,.049,.245)),
 "silver_sedan_car": ((.596,-.160,.153,.205,.374),(-.535,-.158,.153,.205,.374)),
 "yellow_taxi_cab": ((.565,-.194,.163,.210,.369),(-.543,-.194,.163,.210,.369)),
}
BIKE_KEYS={"black_cruiser_motorcycle","blue_motocross_bike","blue_sport_bike_motorcycle","cafe_racer_motorcycle"}

def partition(key, positions, indices):
    bike=key in BIKE_KEYS
    # Keep all source faces, index order, UVs/normals and texture maps.
    groups={"Body":[]}
    centers={}
    volumes={}
    for end, (z,y,r,xin,xout) in zip(("F","R"), CALIBRATION[key]):
        for side in ([0] if bike else [1,-1]):
            # Approved original sedan naming already uses +X as FL. Other
            # source files previously reversed this convention; use unified
            # source +X = L after yaw PI for all new rigs.
            name="Wheel_"+end+("" if bike else "L" if side>0 else "R")
            volumes[name]=(side,z,y,r,xin,xout)
            centers[name]=(0 if bike else side*(xin+xout)*.5,y,z)
            groups[name]=[]
    # A UV island may belong to the body, axle, fork or tire. Connected
    # components that extend substantially outside the measured tire
    # cylinder are not permitted to rotate: frame/fender/door/fork stays
    # attached. Cylinder test uses every triangle vertex, not a centroid.
    parents=list(range(len(positions)))
    def root(i):
        while parents[i]!=i:
            parents[i]=parents[parents[i]]
            i=parents[i]
        return i
    def union(a,b):
        a,b=root(a),root(b)
        if a!=b:parents[b]=a
    for a,b,c in zip(indices[::3],indices[1::3],indices[2::3]):
        union(a,b); union(b,c)
    parts={}
    for start in range(0,len(indices),3):
        tri=indices[start:start+3]
        parts.setdefault(root(tri[0]),[]).extend(tri)
    def radial(p,z,y):
        return hypot(p[1]-y,p[2]-z)
    def inside(p,v,tolerance=1.08):
        side,z,y,r,xin,xout=v
        wide=abs(p[0])<=xout if not side else xin-.012<=p[0]*side<=xout+.008
        return wide and radial(p,z,y)<=r*tolerance
    for tri_indices in parts.values():
        connected=[positions[i] for i in set(tri_indices)]
        selected="Body"
        for name,v in volumes.items():
            if all(inside(p,v,1.12) for p in connected):
                selected=name
                break
        if selected!="Body":
            # Limit each selected island to a physically circular envelope.
            # A few ring vertices may be beyond the fit due source noise.
            groups[selected].extend(tri_indices)
            continue
        # Source UV islands sometimes cross the panel/wheel interface. Only
        # split an island if it is mostly tire and has no long attached limb.
        # A full panel/fork never passes this majority check.
        for name,v in volumes.items():
            near=sum(inside(p,v) for p in connected)
            if near>=.82*len(connected):
                selected=name
                break
        if selected=="Body":
            groups["Body"].extend(tri_indices)
        else:
            v=volumes[selected]
            for start in range(0,len(tri_indices),3):
                tri=tri_indices[start:start+3]
                dest=selected if all(inside(positions[i],v,1.10) for i in tri) else "Body"
                groups[dest].extend(tri)
    # Recover the narrow lower tread of an island welded to a body panel.
    # The lower outer annular band cannot be part of a fender, door, or hub;
    # it is inside the measured wheel contact patch. Upper fork/strut and
    # panel geometry stays stationary, including islands crossing the hub.
    body=groups["Body"]
    remaining=[]
    for start in range(0,len(body),3):
        tri=body[start:start+3]
        selected="Body"
        for name,v in volumes.items():
            side,z,y,r,xin,xout=v
            if all(inside(positions[i],v,1.10)
                   and positions[i][1] < y+.02*r
                   and radial(positions[i],z,y)>.58*r for i in tri):
                selected=name
                break
        if selected=="Body":
            remaining.extend(tri)
        else:
            groups[selected].extend(tri)
    groups["Body"]=remaining
    # Hard geometric guard: every rotating triangle stays in the actual
    # calibrated tire envelope. A round wheel must cover all angular octants
    # near its outer band; no isolated hub or clipped fender may pass.
    assert sum(map(len,groups.values()))==len(indices)
    for name,group in groups.items():
        if name=="Body":continue
        side,z,y,r,xin,xout=volumes[name]
        points=[positions[i] for i in set(group)]
        assert len(group)>=300, (key,name,"too few wheel triangles",len(group)//3)
        assert all(inside(p,volumes[name],1.12) for p in points)
        ymin=min(p[1] for p in points)
        assert abs(ymin-(y-r))<max(.025,r*.16), (key,name,"tire lost bottom",ymin,y-r)
        octants=[0]*8
        for p in points:
            d=radial(p,z,y)
            if .80*r<=d<=1.12*r:
                octants[min(7,int((atan2(p[1]-y,p[2]-z)+pi)*4/pi))]+=1
        assert min(octants)>=8, (key,name,"incomplete tire silhouette",octants)
        # Residual body vertices in the thick lower tire band should be
        # sparse, not a second stationary ring. A few seam vertices are
        # shared with static panels and must stay there to avoid holes.
        left=set()
        for i in set(groups["Body"]):
            p=positions[i]
            tight=abs(p[0]) <= xout*.85 if not side else xin+.020 <= p[0]*side <= xout-.010
            if tight and .80*r<radial(p,z,y)<1.05*r and p[1]<y-.02:
                left.add(i)
        assert len(left)<=max(40, .075*len(points)), (key,name,"stationary tire ring",len(left),len(points))
        print("CALIBRATED WHEEL",key,name,len(group)//3,"triangles", centers[name], "radius",r, "maximum swept ratio",round(max(radial(p,z,y) for p in points)/r,3),flush=True)
    return groups,centers
