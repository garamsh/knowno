# syntax=docker/dockerfile:1.27.1@sha256:4edf897a3ffa55b89f906fc8cc78afdb3f1834cc9c7083565e611a8a7d5fe99e

# The Edge Functions' image for the self-hosted edge runtime. Its context is the repository root,
# `docker build -f supabase/functions.Dockerfile .`. The router in supabase/router/ is the main
# service; the functions sit beside it, as the router expects them.

FROM public.ecr.aws/supabase/edge-runtime:v1.77.4@sha256:ad45164b7548bf5820ed7be714789c17ac2865edce79a09cfb4c3756c3d365a8
COPY supabase/functions /home/deno/functions
COPY supabase/router /home/deno/functions/main
EXPOSE 9000
CMD ["start", "--main-service", "/home/deno/functions/main"]
