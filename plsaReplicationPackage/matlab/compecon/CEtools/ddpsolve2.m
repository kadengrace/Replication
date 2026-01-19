% DDPSOLVE  Solves discrete-state/action dynamic program
% USAGE
%   [v,consume,pstar] = ddpsolve(model,v);
% INPUTS
%   model   : model structure variable (see below)
%   v       : initial guess for value function (optional)
% OUTPUTS
%   v       : value function (nx1 or nxT+1)
%   consume       : optimal controls (nx1 or nxT)
%   pstar   : optimal transition probability matrix (nxn or nxnxT+1)
%
% The possible fields of the model structure variable are:
%   discount  : a scalar on (0,1]
%   reward    : nxm matrix of reward values
%   transfunc : for deterministic problems 
%                  an nxm matrix of values on {1,...,m}
%   transprob : for stochastic problems
%                  mxnxn a set of m nxn probability matrices
%   T         : number of time periods 
%                  (omit or set to inf for infinite horizon problems)
%   vterm     : terminal (time T+1) value function
% discount and reward must be specified. Either transfunc or transprob must
% be specified. If T is omitted, an infinite horizon problem is assumed. 
% If vterm is omitted, the terminal value if assumed to be 0.
%   
% USER OPTIONS (SET WITH OPSET)
%   tol       : convergence tolerance
%   maxit     : maximum number of iterations
%   prtiters  : 0/1 print each iteration
%   algorithm : 'newton' or 'funcit' 
%               for infinite horizon problems (default: 'newton')

% Copyright (c) 1997-2002, Paul L. Fackler & Mario J. Miranda
% paul_fackler@ncsu.edu, miranda.4@osu.edu

function [v,consume,pstar, invest] = ddpsolve(model,v)
% SET CONVERGENCE PARAMETER DEFAULTS
  maxit     = optget('ddpsolve','maxit',100);
  tol       = optget('ddpsolve','tol',sqrt(eps));
  prtiters  = 0;
    
% EXTRACT MODEL STRUCTURE
  delta = model.discount;
  
  f     = model.reward;
  if isfield(model,'horizon')
    T = model.horizon;
  else
    T = inf;
  end
  if isfield(model,'transfunc')
    P = expandg(model.transfunc);
  else
    P = model.transprob;
    [n,m,~] = size(f);
    if length(size(P))==3 & all(size(P)==[m n n])
      P = permute(P,[2 1 3]);
      P = reshape(P,m*n,n);
    elseif length(size(P))==2 & all(size(P)==[n*m n])
    else
      error('P has the wrong size')
    end
    if isfield(model,'transprob_final')
        P_final = model.transprob_final;
        [n,m,~] = size(f);
        if length(size(P_final))==3 & all(size(P_final)==[m n n])
          P_final = permute(P_final,[2 1 3]);
          P_final = reshape(P_final,m*n,n);
        elseif length(size(P_final))==2 & all(size(P_final)==[n*m n])
        else
          error('P_final has the wrong size')
        end
    end
  end
  
  if T <inf, algorithm = 'back';
  else,      algorithm = optget('ddpsolve','algorithm','newton');
  end

  [n,m,~] = size(f);
  if T<inf
    if isfield(model,'vterm') 
      v = model.vterm;
      if size(v,1)~=n
        error('model.vterm has improper size')
      end
    else v=zeros(n,1);
    end
  else
    if nargin<3, v=zeros(n,1); end
  end
  
  % state/control dependent discount factors
  if length(delta)==1
    delta=delta+zeros(n*m*m,1);
  end

% PERFORM NEWTON OR FUNCTION ITERATIONS OR BACKWARD RECURSION
  switch algorithm
  case 'newton'
    if prtiters, disp('Solve Bellman equation via Newton method'); end
    consume=zeros(n,1);
    for it=1:maxit
      vold = v;                             % store old value
      xold=consume;
      [v,consume] = valmax(v,f,P,delta);          % update policy  
      [pstar,fstar,ind] = valpol(consume,f,P);    % induced P and f 
      v = (speye(n)-diagmult(delta(ind),pstar))\fstar;     % update value
      %v = delta*((si-pstar)\fstar);     % update value
      change = norm(v-vold);                % compute change
      if prtiters
        fprintf ('%5i %10.1e\n',it,change)  % print progress
      end
      %if change<tol, break, end;            % convergence check
      if all(consume==xold), break; end
    end
    if change>tol, warning('Failure to converge in ddpsolve'), end
  case 'funcit'
    if prtiters, disp('Solve Bellman equation via function iteration'); end
    for it=1:maxit
      vold = v;                             % store old value
      [v,consume] = valmax(v,f,P,delta);          % update policy
      change = norm(v-vold);                % compute change
      if prtiters 
         fprintf ('%5i %10.1e\n',it,change) % print progress
      end
      if change<tol, break, end;            % convergence check
    end
    pstar = valpol(consume,f,P);
    if change>tol, warning('Failure to converge in ddpsolve'), end
  case 'back'
    if prtiters, disp('Solve Bellman equation via backward recursion'); end
    consume = zeros(n,T);
    invest = zeros(n,T);
    v = [zeros(n,T) v];
    if nargout>2, pstar = zeros(n,n,T); end
            % define some other matrix, P_final as an argument for ddpsolve
            % then add a conditional to the following loop if t==T use
            % P_final. This ensures that the state transition in the final
            % period is different. In this context, that means there is no
            % income in the final period. 
    if isfield(model,'transprob_final')
        % Final period (T) decision
        [v(:,T), consume(:,T), invest(:,T)] = valmax(v(:,T+1),f,P_final,delta);  % Bellman equation
        if nargout>2, pstar(:,:,T) = valpol(consume(:,T),f,P_final); end
        
        % Other periods (T-1 to 1)
        for t=T-1:-1:1
            [v(:,t), consume(:,t), invest(:,t)] = valmax(v(:,t+1),f,P,delta);  % Bellman equation
            if nargout>2, pstar(:,:,t) = valpol(consume(:,t),f,P); end
        end
    else
        % When transprob_final is not specified
        for t=T:-1:1
            [v(:,t), consume(:,t), invest(:,t)] = valmax(v(:,t+1),f,P,delta);  % Bellman equation
            if nargout>2, pstar(:,:,t) = valpol(consume(:,t),f,P); end
        end
    end
  end
  end

function [v,consume, invest] = valmax(v,f,P,delta)
[n,m,~]=size(f);
   
% Debug statements
fprintf('Debug valmax: size(v) = [%s]\n', mat2str(size(v)));
fprintf('Debug valmax: size(f) = [%s]\n', mat2str(size(f)));
fprintf('Debug valmax: size(P) = [%s]\n', mat2str(size(P)));
fprintf('Debug valmax: size(delta) = [%s]\n', mat2str(size(delta)));
fprintf('Debug valmax: n = %d, m = %d', n, m);

[v,consume, invest]=max(f+reshape(delta.*(P*v),n,m,m),[],[2,3]);
end

function [pstar,fstar,ind] = valpol(consume,f,P)
[n,m,~]=size(f);
ind=n*consume+(1-n:0)';
fstar = f(ind);
pstar = P(ind,:);
end

function P = expandg(g)
[n,m] = size(g);
P = sparse(1:n*m,g(:),1,n*m,n);
end
