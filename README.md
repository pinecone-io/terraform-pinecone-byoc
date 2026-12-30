# Pinecone BYOC on Terraform

Terraform modules that run Pinecone's vector database in your own AWS account. `modules/aws` registers
the environment with Pinecone and creates the network, DNS, an EKS cluster, storage, the load balancers
and IAM. Two Helm charts then install the platform on the cluster.

## Install

Follow [Deploy BYOC](https://docs.pinecone.io/guides/production/bring-your-own-cloud/deploy) in the Pinecone docs. The `pc byoc`
commands of the Pinecone CLI write a Terraform root that calls this module, apply it and install the charts.

To connect to an environment, or to tear one down, see
[Connect to and manage BYOC](https://docs.pinecone.io/guides/production/bring-your-own-cloud/connect-and-manage).

## Examples

- [public](examples/public): public and PrivateLink access, a pinecone.io name, a new VPC
- [private-only](examples/private-only): PrivateLink access only
- [byo-subnets](examples/byo-subnets): your existing subnets
- [byo-vpc](examples/byo-vpc): new subnets in your existing VPC
- [custom-domain](examples/custom-domain): your own domain

## Reference

- [modules/aws](modules/aws/README.md): the module's inputs, outputs and usage notes
- [pineconebyoc provider](https://registry.terraform.io/providers/pinecone-io/pineconebyoc/latest/docs):
  the resources that register the environment

## Support

Report issues with this module, or with BYOC in general, in
[this repository](https://github.com/pinecone-io/terraform-pinecone-byoc/issues). Report issues with the
provider in [its repository](https://github.com/pinecone-io/terraform-provider-pineconebyoc/issues).
