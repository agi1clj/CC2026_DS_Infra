variable "acr_sku" {
  description = "Azure Container Registry SKU."
  type        = string
  default     = "Basic"
}

variable "hosting" {
  description = "Where the backend and frontend run: container_apps (Azure Container Apps, no VM quota needed) or app_service (App Service Plan, needs B1 quota). bootstrap.sh sets container_apps for new setups. The default keeps existing App Service setups unchanged. Changing it replaces the apps (new URLs)."
  type        = string
  default     = "app_service"
  nullable    = false

  validation {
    condition     = contains(["container_apps", "app_service"], var.hosting)
    error_message = "hosting must be container_apps or app_service."
  }
}

variable "app_service_sku" {
  description = "SKU of the Linux App Service Plan, used only when hosting is app_service (B1 is the cheapest SKU that supports Always On)."
  type        = string
  default     = "B1"
}

variable "create_web_apps" {
  description = "Create the two apps (and the App Service Plan or Container Apps environment). Set to false only for the very first apply, before the first images exist in ACR."
  type        = bool
  default     = true
  nullable    = false
}

variable "environment" {
  description = "Environment name used in resource names and tags."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev"], var.environment)
    error_message = "Only the dev environment exists; add a new environments/<name> folder for others."
  }
}

variable "location" {
  description = "Azure region. Azure for Students subscriptions only allow a few regions (bootstrap.sh checks the policy)."
  type        = string
  default     = "germanywestcentral"
}

variable "project_name" {
  description = "Short project name used as a prefix in resource names."
  type        = string
  default     = "cc2026"

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,9}$", var.project_name))
    error_message = "Project name must be 2-10 lowercase letters/digits, starting with a letter."
  }
}

variable "student_initials" {
  description = "Student initials used in every resource name, e.g. agi."
  type        = string

  validation {
    condition     = can(regex("^[a-z]{2,5}$", var.student_initials))
    error_message = "Student initials must be 2-5 lowercase letters, e.g. agi."
  }
}

variable "subscription_id" {
  description = "Azure subscription ID to deploy into (not a secret; set by bootstrap.sh)."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F-]{36}$", var.subscription_id))
    error_message = "Subscription ID must be a GUID."
  }
}

variable "teams_webhook_url" {
  description = "Microsoft Teams Workflows webhook URL for pipeline notifications (a secret: GitHub secret TEAMS_WEBHOOK_URL, git-ignored tfvars). Empty disables notifications."
  type        = string
  default     = ""
  sensitive   = true
  nullable    = false
}

variable "cognito_client_id" {
  description = "P3: public app client ID of the Cognito user pool (not a secret). Empty = login not configured."
  type        = string
  default     = ""
  nullable    = false
}

variable "cognito_domain" {
  description = "P3: hosted UI base URL of the Cognito user pool, e.g. https://<prefix>.auth.<region>.amazoncognito.com (used for sign-out)."
  type        = string
  default     = ""
  nullable    = false
}

variable "cognito_issuer" {
  description = "P3: OIDC issuer URL of the Cognito user pool, e.g. https://cognito-idp.<region>.amazonaws.com/<pool id>."
  type        = string
  default     = ""
  nullable    = false
}
