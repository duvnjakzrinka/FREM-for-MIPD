# Description: Utility functions for converting:
### joint multivariate normal distribution to conditional distribution
### between variance, coefficient of variation, covariance, and correlation


### compute conditional distribution parameters from multivariate normal distribution
compute_conditional_mvnorm <- function(
    joint_cov,           # named matrix (Required)
    target_vars,         # vector of names (Required)
    known_vars,          # vector of names (Required)
    joint_mean = NULL,   # named vector (Optional)
    known_values = NULL  # named vector (Optional)
) {
  
  # 1. Extract relevant submatrices from the covariance matrix
  # This can always be done as long as joint_cov is provided
  omega_target_known <- joint_cov[target_vars, known_vars, drop = FALSE]
  omega_known_known <- joint_cov[known_vars, known_vars, drop = FALSE]
  omega_target_target <- joint_cov[target_vars, target_vars, drop = FALSE]
  
  # 2. Compute regression coefficients (sensitivity matrix B)
  # B depends ONLY on the covariance matrix partitions
  B <- omega_target_known %*% solve(omega_known_known)
  rownames(B) <- target_vars
  colnames(B) <- known_vars
  
  # 3. Compute conditional covariance
  # This also depends ONLY on the covariance matrix partitions and B
  omega_cond <- omega_target_target - B %*% t(omega_target_known)
  
  # 4. Conditional logic for the mean
  # Only calculate the conditional mean if the required vectors are provided
  if (!is.null(joint_mean) && !is.null(known_values)) {
    
    mu_target <- joint_mean[target_vars]
    mu_known <- joint_mean[known_vars]
    
    # Compute conditional mean
    mu_cond <- as.vector(mu_target + B %*% (known_values[known_vars] - mu_known))
    names(mu_cond) <- target_vars
    
    return(list(
      conditional_mean = mu_cond,
      conditional_cov = omega_cond,
      coefficients = B
    ))
    
  } else {
    # If means or known values are missing, return only what we can calculate
    return(list(
      conditional_cov = omega_cond,
      coefficients = B
    ))
  }
}


###
# variance (estimated in the log-domain) to coefficient of variation - proper version
trans_var_to_cv <- function(var) { 
  cv <- sqrt(exp(var)-1)*100
  return(cv)
}

# coefficient of variation to variance (estimated in the log-domain) - proper version
trans_cv_to_var <- function(cv) { 
  var <- log((cv/100)^2+1)
  return(var)
}

# coefficient of variation (estimated in the log-domain) to variance - simplified version
# (approximation valid for small var. i.e. <30%)
# CORRECT EQUATION FOR PROPORTIONAL RUV
trans_cv_to_var_simplified <- function(cv) { 
  var <- (cv/100)^2
  return(var)
}

# variance (estimated in the log-domain) to coefficient of variation - simplified version
# (approximation valid for small var. i.e. <30%)
# CORRECT EQUATION FOR PROPORTIONAL RUV
trans_var_to_cv_simplified <- function(var) { 
  cv <- sqrt(var)*100
  return(cv)
}

# correlation to covariance
trans_corr_to_cov <- function(corr, var1, var2) {
  cov <- corr*(sqrt(var1))*(sqrt(var2))
  return(cov)
}

# covariance to correlation
trans_cov_to_corr <- function(cov, var1, var2) {
  corr <- cov/((sqrt(var1))*(sqrt(var2)))
  print(corr)
}
