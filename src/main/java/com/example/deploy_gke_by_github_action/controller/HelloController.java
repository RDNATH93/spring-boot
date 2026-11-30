package com.example.deploy_gke_by_github_action.controller;

import org.springframework.web.bind.annotation.*;

@RestController
class HelloController {
    
  @GetMapping
  public String greet(){
        return "hello world";
  }

}
