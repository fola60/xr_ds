# XR Distributed Systems

This game will help users learn how real systems stay fast and consistent under load by building one.

**Team:** Afolabi Adekanle


## What the learner learns

The basics of distributed systems, the ideas behind every large website and app:

- **Latency and queueing.** Why a server slows down long before it is "full", and why p99 latency breaks before p50.
- **Vertical vs horizontal scaling.** Making one machine faster, then hitting its ceiling and adding more machines.
- **Load balancing.** Spreading traffic across servers with strategies like round robin and least connections.
- **Shared state.** Why servers need a shared database, and how bottlenecks can arise with one.
- **Trade-offs.** Cost against reliability. Users will learn about paying for capacity they might not need, or breaking their SLA. 

## How they learn it

The learner runs a small "data centre" in passthrough. Requests slide in along the floor from a users door, and every response that floats back through it earns coins.

- **Show, try, check.** Each level introduces a problem, the learner will experience how the problem affects their system and then learn how to fix it. For example, Level 1: a single server gets overloaded, the learner buys a faster CPU, and the server can handle the load.
- **An SLA to meet.** A tall tube holds the last 100 requests, sorted fastest to slowest. Rings mark the median and the slowest 1%, and turn red when they miss their targets. Missing the SLA costs money, and failing it for too long ends the run.
- **Hands on building.** Learners buy life size servers, load balancers and databases from a store, place them anywhere, and install parts like CPUs and RAM by hand.
- **Visible systems.** GET and POST requests look different and the size of each request is reflected in the visual size, queues show as lights on the front of each server, and installed parts are visible inside it. Learners can see what is happening to each component.
- **Endless mode.** After the tutorial levels, learners combine everything they have learned into a highscore style endless mode in which all of the concepts of the levels will be combined and they will have to make tradeoffs for cost and reliability

## Technology

- **Godot 4.7** with GDScript
- **Godot OpenXR Vendors** for the Meta Quest 3S: passthrough and the Meta Scene SDK 
- **Godot XR Tools** grabbing, pointing and teleporting
- **Blender**, servers, CPUs, RAM
