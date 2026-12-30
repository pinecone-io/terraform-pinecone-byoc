# Private-only environment

The environment is reachable only through PrivateLink. It has no internet-facing load balancer, and its
index hosts don't resolve from the internet.

This root is the [public example](../public) with one value changed in `terraform.tfvars.example`:

```hcl
public_access_enabled = false
```

Set it before the first apply. To connect a client, see
[Connect over a private endpoint](https://docs.pinecone.io/guides/production/bring-your-own-cloud/connect-and-manage#connect-over-a-private-endpoint).
