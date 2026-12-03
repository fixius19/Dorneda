import {createClient} from "npm:@supabase/supabase-js@2.89.0";
const baseHeaders={"Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS","Content-Type":"application/json","Cache-Control":"no-store"};
async function readBoundedJson(req:Request){
 const reader=req.body?.getReader();
 if(!reader)throw new Error("Missing body");
 const decoder=new TextDecoder("utf-8",{fatal:true});
 let bytes=0,raw="";
 try{
  while(true){
   const {done,value}=await reader.read();
   if(done)break;
   bytes+=value.byteLength;
   if(bytes>8192){void reader.cancel().catch(()=>{});throw new Error("Body too large");}
   raw+=decoder.decode(value,{stream:true});
  }
  raw+=decoder.decode();
  const body=JSON.parse(raw);
  if(!body||typeof body!=="object"||Array.isArray(body))throw new Error("Invalid body");
  return body;
 }finally{reader.releaseLock();}
}
Deno.serve(async req=>{
 const origin=req.headers.get("Origin");
 const allowed=(Deno.env.get("DORNEDA_ALLOWED_ORIGINS")||"").split(",").map(s=>s.trim()).filter(Boolean);
 const headers={...baseHeaders,"Vary":"Origin",...(origin&&allowed.includes(origin)?{"Access-Control-Allow-Origin":origin}:{})};
 const reply=(status:number,body:unknown)=>new Response(JSON.stringify(body),{status,headers});
 if(origin&&!allowed.includes(origin))return reply(403,{error:"Origen no autorizado"});
 if(req.method==="OPTIONS")return new Response(null,{status:204,headers});
 if(req.method!=="POST")return reply(405,{error:"Método no permitido"});
 try{
 const token=req.headers.get("Authorization");
 if(!token?.startsWith("Bearer "))return reply(401,{error:"Acceso no autorizado"});
 const url=Deno.env.get("SUPABASE_URL")!,anon=Deno.env.get("SUPABASE_ANON_KEY")!,secret=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
 const auth={persistSession:false,autoRefreshToken:false,detectSessionInUrl:false};
 const caller=createClient(url,anon,{auth,global:{headers:{Authorization:token}}});
 const identity=await caller.auth.getUser(token.slice(7));
 if(identity.error||!identity.data.user)return reply(401,{error:"Acceso no autorizado"});
 const check=await caller.rpc("is_dorneda_admin");
 if(check.error||check.data!==true)return reply(403,{error:"Acceso no autorizado"});
 const b=await readBoundedJson(req);
 if(b.action==="delete"){
 if(typeof b.user_id!=="string"||!(/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i).test(b.user_id)||b.user_id===identity.data.user.id)return reply(400,{error:"Cuenta no válida"});
 const prepared=await caller.rpc("admin_prepare_account_deletion",{p_user:b.user_id});
 if(prepared.error)return reply(409,{error:"No se autorizó la eliminación"});
 const service=createClient(url,secret,{auth});
 const removed=await service.auth.admin.deleteUser(b.user_id);
 if(removed.error)return reply(409,{error:"Acceso retirado; eliminación pendiente de revisión",account_id:b.user_id});
 return reply(200,{deleted:true});
 }
 if(b.action==="revoke"){
 if(typeof b.user_id!=="string"||!(/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i).test(b.user_id)||b.user_id===identity.data.user.id)return reply(400,{error:"Cuenta no válida"});
 const result=await caller.rpc("admin_revoke_account",{p_user:b.user_id});
 return result.error?reply(409,{error:"No se pudo retirar el acceso"}):reply(200,{revoked:true});
 }
 if(b.action!=="create"||typeof b.email!=="string"||b.email.length>254||!b.email.includes("@")||typeof b.name!=="string"||b.name.trim().length<1||b.name.trim().length>120||typeof b.password!=="string"||b.password.length<6||b.password.length>1024||!["staff","viewer","player","club_friend"].includes(b.role))return reply(400,{error:"Datos no válidos"});
 const service=createClient(url,secret,{auth});
 const created=await service.auth.admin.createUser({email:b.email.trim(),password:b.password,email_confirm:false});
 if(created.error||!created.data.user)return reply(409,{error:"No se pudo crear la cuenta"});
 const id=created.data.user.id;
 const registered=await caller.rpc("admin_register_account",{p_user:id,p_name:b.name,p_role:b.role});
 if(registered.error){
 // Do not delete on ambiguous RPC outcome; report for manual reconciliation.
 return reply(409,{error:"Alta incompleta. Requiere revisión administrativa",account_id:id});
 }
 const redirect=Deno.env.get("DORNEDA_AUTH_REDIRECT_URL");
 if(!redirect)return reply(201,{created:true,user_id:id,confirmation_sent:false});
 const mailer=createClient(url,anon,{auth});
 const confirmation=await mailer.auth.resend({type:"signup",email:b.email.trim(),options:{emailRedirectTo:redirect}});
 return reply(201,{created:true,user_id:id,confirmation_sent:!confirmation.error});
 }catch{return reply(400,{error:"No se pudo procesar la operación"});}
});
