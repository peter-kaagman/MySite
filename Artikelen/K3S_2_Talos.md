# Why I moved from k3s to talos.
## Things get interesting when they break

I started the project Mprjv65 to learn about cloud to learn about cloud computing. The first step were made by creating Docker images containing things like an identity manager, NextCloud and even OpenLDAP. This was a dead end, I missed orkestration. The solution to this was kinda obvious: Kubernetes. 

The first solution I uses was MicroK8S. Something like a no brainer when you use Ubuntu like I do. Allthough these experiments were valluable I got lost in all sort of complexities and started over with K3S. You can read about this change in this article: <link>.

And for the next couple of months I started building my cluster. Allthough cluster? Just one node, and locked in because a proper etcd is missing in the default K3S setup. But I started building my infrastructure none the less. Moved MySite to kubernetes as soon as possible to have workload. And started experimenting with things like ArgoCD, Prometheus, Loki and Grafana to name a few. And my infrastructure grew an grew. Before I realized it I was becomming a GitOps operator, and I liked that way of working. 

At some point I realized that building this infrastructure is a task in itself. I could keep on building, tuning it, learning, without ever installing a real workload. Did I really want to get stuck in infrastructure? So I decided that the infra was "good enough", time to move on.

NextCloud had allway been what I was getting ready for. So I decided to go ahead with that as goal. Getting ready for that I noticed Ubuntu needed a reboot to finish an upgrade. Nothing to special about that, just a fact of life right. Only thing is K3S didn't survice that reboot. Investigating why I found that it had been in trouble for the last couple of weeks. Kubernetes being resiliant as it is had hidden the problem for me. It had kept reconciling to the desired state al that time. Wow!

Turned out that I got hit by an Ubunty kernal messaging fix, and K3S depended on that messaging to operate. I was able to get it up and running again but it made me wonder: is Ubuntu the right OS for kubernetes? Don't get me wrong, I like Ubuntu a lot, but it's just to much os for just kubernetes. To bloated. 

At that point I even wondered if running home to mum (Slackware) would be a solution. But decided against that. There are better solutions.

I decided on Talos. A Linux distribution tailored exspecialy for kubernetes. It would introduce a learning curce (no SSH? How?), but being task specific appealed to me. And it would give me a proper etcd out of the box.

I installed K3S on a vhost. Could have done the same with Talos. But my hypervisor has just 3 workloads: 
- an Ubuntu which mainly serves as my internal DNS
- Home Assistant
- K3S (could be Talos)

But working with kubernetes this year has made me wonder why I still have a hypervisor. The hardware is old (I mean really old). And I could run the workload (HA) on kubernetes. DNS as a primary service will have to run on a Pi (or simular). So I installed Talos directly on metal, a precission workstation I had laying around.

And it turned out just fine. All sort of new ideas where implemented in the Talos setup like Gateway API. Did install Talos as a vhost to add Ollama as a workload. And am running 2 instances of NextCloud, one private and another for a choir both connecting to a EuroOffice instance.

Do have more to write about :D
