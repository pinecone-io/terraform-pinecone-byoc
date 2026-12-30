locals {
  # Names each certificate must prove, keyed by a fixed label: a fresh plan doesn't know the FQDN yet, and
  # for_each keys can't depend on it.
  # A wildcard and its base name share one validation record.
  validated_names = {
    public = {
      apex = var.fqdn
      svc  = "svc.${var.fqdn}"
    }
    private = merge(
      var.pinecone_hosted ? {} : { private = "private.${var.fqdn}" },
      {
        svc        = "svc.private.${var.fqdn}"
        metrics    = "metrics.private.${var.fqdn}"
        prometheus = "prometheus.private.${var.fqdn}"
      },
    )
  }

  certificates = {
    public = {
      domain = "*.${local.validated_names.public.apex}"
      sans   = [local.validated_names.public.apex, "*.${local.validated_names.public.svc}"]
    }
    # On a customer's domain the first name is shortened to fit ACM's 64 characters.
    private = {
      domain = var.pinecone_hosted ? "*.${local.validated_names.private.svc}" : local.validated_names.private.private
      sans = concat(
        var.pinecone_hosted ? [] : ["*.${local.validated_names.private.svc}"],
        [local.validated_names.private.metrics, local.validated_names.private.prometheus],
      )
    }
  }

  # Nothing is requested before the FQDN is delegated, so ACM's 72-hour validation window never starts early.
  requested_certificates = var.dns_delegated ? local.certificates : {}
  validation_records = var.dns_delegated ? merge([
    for cert, names in local.validated_names : {
      for label, name in names : "${cert}-${label}" => { cert = cert, name = name }
    }
  ]...) : {}

  validation_options = {
    for key, v in local.validation_records : key => [
      for o in aws_acm_certificate.this[v.cert].domain_validation_options : o if trimprefix(o.domain_name, "*.") == v.name
    ][0]
  }
}

# A certificate authority looks for CAA records from each name up to the first parent that has one. These end the
# lookup inside the environment's zone. ACM refuses a certificate when it can't finish it. The app's gateway gets its
# certificate for the private names from Let's Encrypt.
resource "aws_route53_record" "caa" {
  for_each = {
    apex    = { name = var.fqdn, issuers = ["amazon.com"] }
    private = { name = "private.${var.fqdn}", issuers = ["amazon.com", "letsencrypt.org"] }
  }

  zone_id = var.zone_id
  name    = each.value.name
  type    = "CAA"
  records = [for issuer in each.value.issuers : "0 issue \"${issuer}\""]
  ttl     = 300
}

resource "aws_acm_certificate" "this" {
  for_each = local.requested_certificates

  domain_name               = each.value.domain
  subject_alternative_names = each.value.sans
  validation_method         = "DNS"

  tags = merge(var.tags, { Name = "${var.name_prefix}-${each.key}-cert-${local.slug_suffix}" })

  # The records and the delegation must exist before AWS looks for them. The names don't come from the delegation:
  # a replaced cluster registers and delegates again, and must not replace certificates the listeners use.
  depends_on = [aws_route53_record.caa, var.delegated_fqdn]

  # No create_before_destroy: it would spread to the registration and the cluster, whose names can't exist twice.
  lifecycle {
    precondition {
      condition     = length(each.value.domain) <= 64
      error_message = "${each.value.domain} is longer than the 64 characters ACM allows a certificate's first name. Use a shorter domain."
    }

    # A refused certificate stays refused and stays in the state, so applying again would only fail again.
    postcondition {
      condition     = self.status != "FAILED"
      error_message = "AWS refused the ${each.key} certificate, ${self.arn}. Request a new one: plan again with -replace='module.pinecone_byoc.module.ingress.aws_acm_certificate.this[\"${each.key}\"]' and apply that plan. If more than one certificate was refused, pass every -replace in the same command. If your root's module block isn't named pinecone_byoc, use its name."
    }
  }
}

resource "aws_route53_record" "validation" {
  for_each = local.validation_records

  zone_id = var.zone_id
  name    = local.validation_options[each.key].resource_record_name
  type    = local.validation_options[each.key].resource_record_type
  records = [local.validation_options[each.key].resource_record_value]
  ttl     = 300
}

resource "aws_acm_certificate_validation" "this" {
  for_each = aws_acm_certificate.this

  certificate_arn = each.value.arn
  validation_record_fqdns = [
    for key, record in aws_route53_record.validation : record.fqdn if local.validation_records[key].cert == each.key
  ]
}
