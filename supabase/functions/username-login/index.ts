import { createClient } from "npm:@supabase/supabase-js@2.89.0";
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
 const {username,password}=await readBoundedJson(req);
 if(typeof username!=="string"||typeof password!=="string"||password.length<6||password.length>1024||!(/^[a-z0-9_]{3,30}$/).test(username.trim().toLowerCase()))return reply(400,{error:"Credenciales incorrectas"});
 const url=Deno.env.get("SUPABASE_URL")!,secret=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,anon=Deno.env.get("SUPABASE_ANON_KEY")!;
 const options={auth:{persistSession:false,autoRefreshToken:false,detectSessionInUrl:false}};
 const service=createClient(url,secret,options);
 const limit=await service.rpc("consume_dorneda_login_attempt",{p_username:username.trim().toLowerCase()});
 if(limit.error)return reply(503,{error:"Acceso temporalmente no disponible"});
 if(limit.data!==true)return reply(429,{error:"Demasiados intentos. Inténtalo más tarde."});
 const lookup=await service.rpc("resolve_dorneda_login",{p_username:username});
 if(lookup.error)return reply(503,{error:"Acceso temporalmente no disponible"});
 const auth=createClient(url,anon,options);
 const result=await auth.auth.signInWithPassword({email:lookup.data||"unassigned-login@invalid.example",password});
 if(result.error?.status===429)return reply(429,{error:"Demasiados intentos. Inténtalo más tarde."});
 if(!lookup.data||result.error||!result.data.session)return reply(401,{error:"Credenciales incorrectas"});
 return reply(200,{access_token:result.data.session.access_token,refresh_token:result.data.session.refresh_token});
 }catch{return reply(400,{error:"No se pudo procesar el acceso"});}
});
