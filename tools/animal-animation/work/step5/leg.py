# Final three-link solve. Work in body coordinates before the turn trajectory is applied.
def triangle(a,c,upper,lower,pole):
 line=c-a;d=max(.00001,line.length);e=line/d
 x=(upper*upper-lower*lower+d*d)/(2*d)
 y=math.sqrt(max(0.,upper*upper-x*x))
 pole=pole-e*pole.dot(e)
 return a+e*x+pole.normalized()*y
def bounded_turn(base,target,degrees):
 a=base.rotation_difference(target).angle
 if a>pi:a=2*pi-a
 return base.slerp(target,min(1,R(degrees)/max(a,1.e-6)))
def rechain(body,ang,key):
 for footid in ('fl','fr','bl','br'):
  front=footid[0]=='f';side=1 if footid[1]=='l' else -1
  arm='leg_'+footid;elbow='lower_'+footid
  hinge=('Wrist_' if front else 'Hock_')+footid
  paw='foot_'+footid;toe='Toe_'+footid;cuff='Cuff_'+footid
  A,B,H,F=[P[n] for n in [arm,elbow,hinge,paw]]
  a=body[arm];e=body[elbow];f=body[paw]
  upper,fore,hand=(A-B).length,(B-H).length,(H-F).length
  line=f-a
  # Straightened limbs need a small bend reserve, so velocity stays finite at full reach.
  L=(B-F).length
  if front:
   L=min(fore+hand-.012,L+.014)
  else:
   L+=.105*soft((line.length-3.32)/.68)
  over=line.length-(upper+L-.056)
  relax=.5*(over+math.sqrt(over*over+.0095))
  a+=line.normalized()*relax
  line=f-a
  # Use a persistent pole basis. Crossing a straight leg must not flip the elbow to the other side.
  principal=(F-A).rotation_difference(line)@V((.1*side,1 if front else -1,0))
  original=e-a;axis=line.normalized()
  lateral=original.dot(V((1,0,0)))-axis.x*original.dot(axis)
  pole=principal+V((min(.35,max(-.35,lateral))*.42,0,0))
  if key in ('die','Knockout'):
   pole.x+=side*(.4 if front else .33)*soft((3.6-a.z)/1.32)
  knee=triangle(a,f,upper,L,pole)
  travel=(F-B).rotation_difference(f-knee)
  ankle=triangle(knee,f,fore,hand,travel@(H-B))
  body[arm]=a;body[elbow]=knee;body[hinge]=ankle
  for node,ref,actual in ((arm,B-A,knee-a),(elbow,H-B,ankle-knee),(hinge,F-H,f-ankle)):
   ang[node]=ref.rotation_difference(actual)
  q=ang[paw]
  toeDelta=q.inverted()@ang[toe]
  if front and key in ('Groom','attack','Heavy','win','pounce','flare','sunfall','Jump','Land'):
   fup=soft((f.z-F.z-.12)/.82)
   if key=='attack':
    q=q.slerp(ang[hinge],.69*fup)
   else:
    q=q.slerp(bounded_turn(q,ang[hinge],23),.89*fup)
  if not front and key in ('Run','Sprint','Accel','Brake','walk','Trot','Reverse','Left','Right','Sharp','Jump','Land','Stop'):
   active=soft((f.z-F.z-.03)/.54)
   q=q.slerp(bounded_turn(q,ang[hinge],14),.63*active)
  ang[paw]=q
  # The toe shells rotate around the paw joint. A single rigid gold band shares its socket.
  ang[toe]=q@bounded_turn(Q(),toeDelta,8.0)
  body[toe]=f+q@(P[toe]-F)
  turn=bounded_turn(q,q.slerp(ang[hinge],.19),7.0)
  socket=V((0,.025,.175))
  body[cuff]=f+q@socket-turn@socket
  ang[cuff]=turn
